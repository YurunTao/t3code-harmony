/**
 * Connection graph assembly — the HarmonyOS counterpart of `apps/mobile-nitro/src/connection/runtime.ts`.
 *
 * It wires the six native-backed layers (WebSocket, HTTP, crypto, storage, platform signals, relay)
 * beneath `Connection.layerWithOptions`, plus the shell snapshot loader, into a single closed layer that
 * `runtime.ts` hands to a `ManagedRuntime`. Phase 0 scopes this to the shell/project/thread-list snapshot;
 * the per-thread detail loaders (`BoundedThreadSnapshotLoader`, `ThreadHistoryController`) and the
 * pull-request diff loader land with the Phase 1 chat timeline and Phase 2 review respectively.
 */

import { Connection } from "@t3tools/client-runtime/connection";
import { ShellSnapshotLoader } from "@t3tools/client-runtime/state/shell";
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
);

/** Host layers plus the T3 Connect relay client and its DPoP signer. */
const layerHostWithRelay = ohosRelayLayer.pipe(Layer.provideMerge(layerHost));

/**
 * The closed connection layer: registry, supervisor, discovery, snapshot loader, and every native
 * service they need. Consumed by `runtime.ts` via `ManagedRuntime.make`.
 */
export const layerConnection = Layer.mergeAll(ShellSnapshotLoader.layer).pipe(
  Layer.provideMerge(
    Connection.layerWithOptions({
      // A phone/tablet uses the responsive route order; 2in1 could opt into "saved".
      routeOrder: "responsive",
      ...serverConfigOptions,
      // HarmonyOS sockets carry handshake headers natively, so skip the browser ticket exchange.
      directWebSocketHeaders: true,
      pingInterval: "10 seconds",
    }),
  ),
  Layer.provideMerge(layerHostWithRelay),
);
