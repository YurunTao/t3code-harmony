/**
 * Bundle entry for the HarmonyOS `commons/t3runtime` module.
 *
 * `tools/bundle-client-runtime.mjs` compiles this (and everything it pulls in transitively — the
 * client-runtime connection graph, contracts, shared, effect, gt-i18n, @noble/curves) into a single
 * ESM file at `commons/t3runtime/src/main/js/t3runtime.js`. The ArkTS layer imports that file and talks
 * to it exclusively through the `T3Runtime` facade, so no Effect types cross the boundary.
 */

export { T3Runtime } from "./runtime.ts";
export type {
  EnvironmentSummary,
  EnvironmentsWatcher,
  PairingInput,
  Unsubscribe,
} from "./runtime.ts";

export { setNativeHost, hasNativeHost } from "./nativeHost.ts";
export type {
  NativeAppState,
  NativeDeviceInfo,
  NativeHeader,
  NativeHost,
  NativeHttpRequest,
  NativeHttpResponse,
  NativeLogLevel,
  NativeNetworkKind,
  NativeNetworkPath,
  NativeNetworkStatus,
  NativeSocketBridge,
  NativeSubscription,
} from "./nativeHost.ts";

export { installGlobals } from "./globals.ts";
