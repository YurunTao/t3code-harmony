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

// Design tokens synced from upstream shared/themePalettes (the plan's "令牌同步" requirement).
// The mobile default theme "t3-code" is hex-based, so ArkUI can render it directly; the five
// oklch built-in themes are exported too but need a color conversion layer before ArkUI use.
export {
  T3_CODE_LIGHT_THEME_COLORS,
  T3_CODE_DARK_THEME_COLORS,
  MOBILE_DEFAULT_THEME_ID,
  BUILT_IN_THEME_IDS,
  getThemeColorsForAppearance,
} from "@t3tools/shared/themePalettes";
export type {
  ThemeAppearance,
  ThemeColorRole,
  ThemeColors,
  ThemeDefinition,
} from "@t3tools/shared/themePalettes";

export { installGlobals } from "./globals.ts";
