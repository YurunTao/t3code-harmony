/**
 * Thin ArkTS facade over the bundled `T3Runtime`.
 *
 * Owns the app-lifecycle concerns the raw runtime leaves to the caller: build the `HarmonyNativeHost`
 * against a cache directory, create the runtime once, and hand the page layer a stable singleton. Pages
 * never touch the JS bundle directly — they go through this client so the host wiring stays in one place.
 */

import { T3Runtime } from "../js/t3runtime.js";
import type { EnvironmentSummary, PairingInput } from "../js/t3runtime.js";
import { HarmonyNativeHost } from "./HarmonyNativeHost.ets";

export class T3RuntimeClient {
  private static instance: T3RuntimeClient | undefined = undefined;
  private runtime: T3Runtime | undefined = undefined;

  static shared(): T3RuntimeClient {
    if (T3RuntimeClient.instance === undefined) {
      T3RuntimeClient.instance = new T3RuntimeClient();
    }
    return T3RuntimeClient.instance;
  }

  /** Create the runtime against `cacheDir` and `filesDir` (the ability's el2 sandbox). Idempotent. */
  start(cacheDir: string, filesDir?: string): void {
    if (this.runtime !== undefined) {
      return;
    }
    this.runtime = T3Runtime.create(new HarmonyNativeHost(cacheDir, filesDir));
  }

  /**
   * The raw runtime, for binding the reactive stores (EnvironmentStore/ShellStore/ThreadStore).
   * Throws if `start()` has not run yet.
   */
  getRuntime(): T3Runtime {
    return this.require();
  }

  registerPairing(input: PairingInput): Promise<string> {
    return this.require().registerPairing(input);
  }

  listEnvironments(): Promise<readonly EnvironmentSummary[]> {
    return this.require().listEnvironments();
  }

  watchEnvironments(callback: (environments: readonly EnvironmentSummary[]) => void): () => void {
    return this.require().watchEnvironments(callback);
  }

  async dispose(): Promise<void> {
    if (this.runtime !== undefined) {
      await this.runtime.dispose();
      this.runtime = undefined;
    }
  }

  private require(): T3Runtime {
    if (this.runtime === undefined) {
      throw new Error("T3RuntimeClient.start(cacheDir) must be called before use");
    }
    return this.runtime;
  }
}
