/**
 * Bundle entry point. `tools/bundle-client-runtime.mjs` compiles this (and everything it pulls in —
 * the @t3tools/client-runtime connection graph, contracts, shared, effect, noble) into the single ESM
 * file `commons/t3runtime/src/main/js/t3runtime.js` that the ArkTS HAR imports.
 *
 * The public surface is the `T3Runtime` facade plus the `NativeHost` contract the ArkTS layer implements.
 */

export { T3Runtime } from "./runtime.ts";
export type {
  Disposer,
  EnvironmentSummary,
  EnvironmentsWatcher,
  PairingInput,
  SendMessageOptions,
  ShellSnapshot,
  ShellWatcher,
  ThreadSnapshot,
  ThreadWatcher,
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
