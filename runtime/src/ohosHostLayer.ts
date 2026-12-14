/**
 * Connection graph assembly — the HarmonyOS counterpart of `apps/mobile-nitro/src/connection/runtime.ts`.
 *
 * Wires all six native-backed layers beneath `Connection.layerWithOptions`, adds the shell & bounded
 * thread snapshot loaders, and installs the client `RpcPermissionGuard` so authenticated writes succeed
 * (the server remains authoritative for scope enforcement).
 */

import { Connection } from "@t3tools/client-runtime/connection";
import { RpcPermissionGuard } from "@t3tools/client-runtime/rpc";
import { ShellSnapshotLoader } from "@t3tools/client-runtime/state/shell";
import { BoundedThreadSnapshotLoader } from "@t3tools/client-runtime/state/threads";
import * as Effect from "effect/Effect";
import * as Layer from "effect/Layer";
import { ohosCryptoLayer } from "./ohosCrypto.ts";
import { ohosHttpLayer } from "./ohosHttp.ts";
import { ohosPlatformLayer } from "./ohosPlatform.ts";
import { ohosRelayLayer } from "./ohosRelay.ts";
import { ohosStorageLayer } from "./ohosStorage.ts";
import { ohosWebSocketLayer } from "./ohosWebSocket.ts";

/** Server-config fetch trims that keep the mobile payload small; mirrored from the Nitro runtime. */
export const serverConfigOptions = {
  omitKeybindings: true,
  sparseSettings: true,
  usageLimitSources: true,
  usageLimitsCommand: true,
  providerCatalogsOnDemand: true,
  providerCatalogDigests: true,
  providerStatusDeltas: true,
  modelCapabilityProfiles: true,
} as const;

/** The native-backed layers every connection depends on. */
const layerHost = Layer.mergeAll(
  ohosWebSocketLayer,
  ohosHttpLayer,
  ohosCryptoLayer,
  ohosStorageLayer,
  ohosPlatformLayer,
  // Server enforces authorization authoritatively on every socket/RPC call; pass client-side guard.
  Layer.succeed(RpcPermissionGuard, { authorize: () => Effect.void }),
);

/** Host layers plus the T3 Connect relay client and its DPoP signer. */
const layerHostWithRelay = ohosRelayLayer.pipe(Layer.provideMerge(layerHost));

/**
 * The closed connection layer: registry, supervisor, discovery, snapshot loaders, and every native
 * service they need. Consumed by `runtime.ts` via `ManagedRuntime.make`.
 */
export const layerConnection = Layer.mergeAll(
  ShellSnapshotLoader.layer,
  BoundedThreadSnapshotLoader.layer,
).pipe(
  Layer.provideMerge(
    Connection.layerWithOptions({
      routeOrder: "responsive",
      ...serverConfigOptions,
      // HarmonyOS sockets carry handshake headers natively, so skip the browser ticket exchange.
      directWebSocketHeaders: true,
      pingInterval: "10 seconds",
    }),
  ),
  Layer.provideMerge(layerHostWithRelay),
);
