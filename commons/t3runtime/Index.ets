/**
 * Public API of the `t3runtime` HAR.
 *
 * Pages import from here; the JS bundle and the kit-backed host stay encapsulated behind this surface.
 */

export { T3RuntimeClient } from "./src/main/ets/T3RuntimeClient.ets";
export { HarmonyNativeHost } from "./src/main/ets/HarmonyNativeHost.ets";
export { AppStateManager } from "./src/main/ets/AppStateManager.ets";

export type {
  EnvironmentSummary,
  PairingInput,
  NativeHost,
  NativeDeviceInfo,
} from "./src/main/js/t3runtime.js";
