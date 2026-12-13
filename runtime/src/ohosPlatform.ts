/**
 * Platform signals & capabilities — the HarmonyOS counterpart of
 * `apps/mobile-nitro/src/connection/platform.ts` and `appStateWakeups.ts`.
 *
 * Answers the three questions the connection supervisor asks continuously:
 *  1. Is the network up, and did the transport family just change (Wi-Fi → cellular)?  → reconnect probe.
 *  2. Did the app just return from the background, and for how long?                   → probe vs. long reconnect.
 *  3. What can this client do (cloud session, SSH gateway, presentation metadata)?      → server gating.
 *
 * Every `getNativeHost()` call is deferred until a layer builds or an effect runs — never at module
 * evaluation — because the bundle is imported before the ArkTS layer registers the host. Phase 0 runs
 * without a T3 Connect session, so `CloudSession` reports "not signed in"; direct pairing ignores it.
 */

import { ConnectionBlockedError, Connectivity, Wakeups } from "@t3tools/client-runtime/connection";
import { ClientCapabilities, PlatformConnectionSource } from "@t3tools/client-runtime/platform";
import * as Context from "effect/Context";
import * as Effect from "effect/Effect";
import * as Layer from "effect/Layer";
import * as Option from "effect/Option";
import * as Queue from "effect/Queue";
import * as Stream from "effect/Stream";
import { getNativeHost, type NativeNetworkPath } from "./nativeHost.ts";
import { ohosCacheLayer, ohosQueryStoreLayer } from "./ohosCache.ts";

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

// Stands in for "when the process started"; the bundle loads with the app.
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

const layerWakeups = Wakeups.layer({
  changes: Stream.mergeAll([applicationActiveChanges, networkPathChanges], {
    concurrency: "unbounded",
  }),
});

const unsupported = (feature: string) =>
  new ConnectionBlockedError({
    reason: "unsupported",
    detail: `${feature} environments are only available in the desktop app.`,
  });

const layerCapabilities = Layer.succeedContext(
  Context.make(
    ClientCapabilities.CloudSession,
    ClientCapabilities.CloudSession.of({
      // Phase 0: no T3 Connect sign-in. Direct pairing does not consult this.
      identity: Effect.sync(() => Option.none()),
      clerkToken: Effect.fail(
        new ConnectionBlockedError({
          reason: "authentication",
          detail: "Sign in to T3 Connect to connect this environment.",
        }),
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
          // Metadata is a plain object built when the layer is constructed, so it cannot read the host.
          // Phase 0 reports a fixed HarmonyOS identity; the device label can be threaded through later.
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
