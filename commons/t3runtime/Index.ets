/**
 * Public API of the `t3runtime` HAR.
 *
 * Pages import from here; the JS bundle and the HarmonyOS native host stay encapsulated behind this
 * surface. Also re-exports the reactive stores, theme tokens, and view-models the UI builds on.
 */

export { T3RuntimeClient } from "./src/main/ets/T3RuntimeClient.ets";
export { HarmonyNativeHost } from "./src/main/ets/HarmonyNativeHost.ets";
export { AppStateManager } from "./src/main/ets/AppStateManager.ets";

// Reactive state stores + view-models.
export { EnvironmentStore, ShellStore, ThreadStore } from "./src/main/ets/store/Stores.ets";
export { themeStore, ThemeStore } from "./src/main/ets/store/Theme.ets";
export type { ColorSchemePreference, ThemeAppearance, ThemeColors } from "./src/main/ets/store/Theme.ets";
export {
  parseShell,
  parseThread,
} from "./src/main/ets/store/Models.ets";
export type {
  ParsedShell,
  ParsedThread,
  ProjectRow,
  ThreadItem,
  ThreadItemKind,
  ThreadRow,
  ThreadStatus,
} from "./src/main/ets/store/Models.ets";

// Facade + native-host types.
export { T3Runtime } from "./src/main/js/t3runtime.js";
export type {
  Disposer,
  EnvironmentSummary,
  NativeDeviceInfo,
  NativeHost,
  NativeUrlProviders,
  PairingInput,
  ShellSnapshot,
  ShellWatcher,
  ThreadSnapshot,
  ThreadWatcher,
  EnvironmentsWatcher,
} from "./src/main/js/t3runtime.js";
