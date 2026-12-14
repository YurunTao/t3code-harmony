/**
 * Platform signals & capabilities — the HarmonyOS counterpart of
 * `apps/mobile-nitro/src/connection/platform.ts` and `appStateWakeups.ts`.
 *
 * Answers the three questions the connection supervisor asks continuously:
 *  1. Is the network up, and did the transport family just change (Wi-Fi → cellular)?  → reconnect probe.
 *  2. Did the app just return from the background, and for how long?                   → probe vs. long reconnect.
 *  3. What can this client do (T3 Connect Clerk CloudSession, presentation metadata)?  → server & relay gating.
 */

import {
  ConnectionBlockedError,
  ConnectionTransientError,
  Connectivity,
  Wakeups,
} from "@t3tools/client-runtime/connection";
import { ClientCapabilities, PlatformConnectionSource } from "@t3tools/client-runtime/platform";
import * as Context from "effect/Context";
import * as Effect from "effect/Effect";
import * as Layer from "effect/Layer";
import * as Option from "effect/Option";
import * as Queue from "effect/Queue";
import * as Stream from "effect/Stream";
import { getNativeHost, type NativeNetworkPath } from "./nativeHost.ts";
import { ohosCacheLayer, ohosQueryStoreLayer } from "./ohosCache.ts";
import { CLERK_RELAY_JWT_TEMPLATE, ohosClerk } from "./ohosClerk.ts";

const LONG_BACKGROUND_AFTER_MS = 10_000;
/** A process that becomes active this soon after it started is launching, not returning. */
const LAUNCH_ACTIVATION_WITHIN_MS = 5_000;

type ApplicationActiveWakeup = "application-active-probe" | "application-active-long";

/** Classify a return to `active` as a brief switch (`probe`) or a long suspension (`long`). */
export function resolveApplicationActiveWakeup(input: {
  readonly nativeBackgroundDurationMs: number | undefined;
  readonly fallbackBackgroundedAtMs: number | null;
  readonly nowMs: number;
  readonly launchedAtMs?: number | null;
}): ApplicationActiveWakeup | null {
  if (input.launchedAtMs != null && input.nowMs - input.launchedAtMs < LAUNCH_ACTIVATION_WITHIN_MS) {
    return null;
  }
  if (
    input.nativeBackgroundDurationMs !== undefined &&
    Number.isFinite(input.nativeBackgroundDurationMs) &&
    input.nativeBackgroundDurationMs >= 0
  ) {
    return input.nativeBackgroundDurationMs >= LONG_BACKGROUND_AFTER_MS
      ? "application-active-long"
      : "application-active-probe";
  }
  if (input.fallbackBackgroundedAtMs === null) return null;
  return input.nowMs - input.fallbackBackgroundedAtMs >= LONG_BACKGROUND_AFTER_MS
    ? "application-active-long"
    : "application-active-probe";
}

const statusOf = (path: NativeNetworkPath) =>
  path.status === "online" || path.status === "offline" ? path.status : "unknown";

const processStartedAtMs = Date.now();

const layerConnectivity = Connectivity.layer({
  status: Effect.sync(() => statusOf(getNativeHost().currentNetworkPath())),
  changes: Stream.callback((queue) =>
    Effect.acquireRelease(
      Effect.sync(() => {
        const host = getNativeHost();
        const offer = () => Queue.offerUnsafe(queue, statusOf(host.currentNetworkPath()));
        const stopNetwork = host.onNetworkPathChange(offer);
        const stopAppState = host.onAppStateChange((state) => {
          if (state === "active") offer();
        });
        return () => {
          stopNetwork.remove();
          stopAppState.remove();
        };
      }),
      (stop) => Effect.sync(stop),
    ).pipe(Effect.asVoid),
  ),
});

/** Wake on interface moves too; online/offline alone misses Wi-Fi to cellular. */
const networkPathChanges = Stream.callback<"network-changed">((queue) =>
  Effect.acquireRelease(
    Effect.sync(() => {
      const host = getNativeHost();
      let previous = host.currentNetworkPath();
      const sub = host.onNetworkPathChange((path) => {
        if (path.status === "online" && previous.status === "online" && path.kind !== previous.kind) {
          Queue.offerUnsafe(queue, "network-changed");
        }
        previous = path;
      });
      return () => sub.remove();
    }),
    (stop) => Effect.sync(stop),
  ).pipe(Effect.asVoid),
);

const applicationActiveChanges = Stream.callback<ApplicationActiveWakeup>((queue) =>
  Effect.acquireRelease(
    Effect.sync(() => {
      const host = getNativeHost();
      let backgroundedAtMs: number | null = host.currentAppState() === "background" ? Date.now() : null;
      let launchedAtMs: number | null = host.currentAppState() === "active" ? null : processStartedAtMs;
      const sub = host.onAppStateChange((state) => {
        if (state === "background") {
          backgroundedAtMs = Date.now();
          return;
        }
        if (state !== "active") return;
        const wakeup = resolveApplicationActiveWakeup({
          nativeBackgroundDurationMs: undefined,
          fallbackBackgroundedAtMs: backgroundedAtMs,
          nowMs: Date.now(),
          launchedAtMs,
        });
        backgroundedAtMs = null;
        launchedAtMs = null;
        if (wakeup !== null) Queue.offerUnsafe(queue, wakeup);
      });
      return () => sub.remove();
    }),
    (stop) => Effect.sync(stop),
  ).pipe(Effect.asVoid),
);

/** Wake RelayEnvironmentDiscovery and supervisors whenever T3 Connect signs in or out. */
const cloudAuthChanges = Stream.callback<"credentials-changed">((queue) =>
  Effect.acquireRelease(
    Effect.sync(() => {
      let lastUserId = ohosClerk.getAccount()?.userId ?? "";
      return ohosClerk.onChange((account) => {
        const nextUserId = account?.userId ?? "";
        if (nextUserId !== lastUserId) {
          lastUserId = nextUserId;
          Queue.offerUnsafe(queue, "credentials-changed");
        }
      });
    }),
    (stop) => Effect.sync(stop),
  ).pipe(Effect.asVoid),
);

const layerWakeups = Wakeups.layer({
  changes: Stream.mergeAll([applicationActiveChanges, networkPathChanges, cloudAuthChanges], {
    concurrency: "unbounded",
  }),
});

const unsupported = (feature: string) =>
  new ConnectionBlockedError({
    reason: "unsupported",
    detail: `${feature} environments are only available in the desktop app.`,
  });

// Authorization compares CloudSession identities by reference (`===`), so keep a stable object per userId.
let cachedCloudIdentity: { readonly accountId: string } | null = null;

function stableCloudIdentity(): Option.Option<{ readonly accountId: string }> {
  const account = ohosClerk.getAccount();
  if (account === null) {
    cachedCloudIdentity = null;
    return Option.none();
  }
  if (cachedCloudIdentity === null || cachedCloudIdentity.accountId !== account.userId) {
    cachedCloudIdentity = { accountId: account.userId };
  }
  return Option.some(cachedCloudIdentity);
}

const layerCapabilities = Layer.succeedContext(
  Context.make(
    ClientCapabilities.CloudSession,
    ClientCapabilities.CloudSession.of({
      identity: Effect.sync(() => stableCloudIdentity()),
      clerkToken: Effect.tryPromise({
        try: () => ohosClerk.getToken(CLERK_RELAY_JWT_TEMPLATE),
        catch: (cause) =>
          new ConnectionTransientError({
            reason: "network",
            detail: cause instanceof Error ? cause.message : "Could not read T3 Connect session token.",
          }),
      }).pipe(
        Effect.flatMap((token) =>
          token !== null && token.length > 0
            ? Effect.succeed(token)
            : Effect.fail(
                new ConnectionBlockedError({
                  reason: "authentication",
                  detail: "Sign in to T3 Connect to connect this environment.",
                }),
              ),
        ),
      ),
    }),
  ).pipe(
    Context.add(
      ClientCapabilities.PrimaryEnvironmentAuth,
      ClientCapabilities.PrimaryEnvironmentAuth.of({ bearerToken: Effect.succeedNone }),
    ),
    Context.add(ClientCapabilities.AnalyticsDevice, { id: Effect.succeedNone }),
    Context.add(
      ClientCapabilities.RelayDeviceIdentity,
      ClientCapabilities.RelayDeviceIdentity.of({ deviceId: Effect.succeedNone }),
    ),
    Context.add(
      ClientCapabilities.ClientPresentation,
      ClientCapabilities.ClientPresentation.of({
        metadata: {
          label: "T3 Code Harmony",
          deviceType: "mobile",
          os: "HarmonyOS",
          surface: "mobile",
        },
      }),
    ),
    Context.add(
      ClientCapabilities.SshEnvironmentGateway,
      ClientCapabilities.SshEnvironmentGateway.of({
        provision: Effect.fn("ClientCapabilities.SshEnvironmentGateway.provision")(() =>
          Effect.fail(unsupported("SSH")),
        ),
        prepare: Effect.fn("ClientCapabilities.SshEnvironmentGateway.prepare")(() =>
          Effect.fail(unsupported("SSH")),
        ),
        disconnect: Effect.fn("ClientCapabilities.SshEnvironmentGateway.disconnect")(() => Effect.void),
      }),
    ),
  ),
);

const layerPlatformConnectionSource = Layer.succeed(
  PlatformConnectionSource.PlatformConnectionSource,
  PlatformConnectionSource.PlatformConnectionSource.of({ registrations: Stream.empty }),
);

/** The platform layer the connection graph merges. */
export const ohosPlatformLayer = Layer.mergeAll(
  layerConnectivity,
  layerWakeups,
  layerCapabilities,
  layerPlatformConnectionSource,
  ohosCacheLayer,
  ohosQueryStoreLayer,
);
