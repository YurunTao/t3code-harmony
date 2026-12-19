/**
 * Thin ArkTS facade over the bundled `T3Runtime`.
 *
 * Owns the app-lifecycle concerns the raw runtime leaves to the caller: build the `HarmonyNativeHost`
 * against a cache directory + `UIAbilityContext`, create the runtime once, route incoming OAuth/pairing
 * deep links, and hand the page layer a stable singleton.
 */

import { common } from "@kit.AbilityKit";
import { T3Runtime } from "../js/t3runtime.js";
import type { CloudAccountView, EnvironmentSummary, PairingInput } from "../js/t3runtime.js";
import { attachmentPicker } from "./AttachmentPicker.ets";
import { HarmonyNativeHost } from "./HarmonyNativeHost.ets";
import { composerDraftStore } from "./store/DraftStore.ets";
import { preferencesStore } from "./store/Preferences.ets";
import { voiceInputManager } from "./VoiceInputManager.ets";

export class T3RuntimeClient {
  private static instance: T3RuntimeClient | undefined = undefined;
  private runtime: T3Runtime | undefined = undefined;
  private host: HarmonyNativeHost | undefined = undefined;

  static shared(): T3RuntimeClient {
    if (T3RuntimeClient.instance === undefined) {
      T3RuntimeClient.instance = new T3RuntimeClient();
    }
    return T3RuntimeClient.instance;
  }

  /** Create the runtime against `cacheDir`, `filesDir`, and the ability context. Idempotent. */
  start(cacheDir: string, filesDir?: string, abilityContext?: common.UIAbilityContext): void {
    voiceInputManager.setContext(abilityContext);
    attachmentPicker.setContext(abilityContext, cacheDir);
    if (this.runtime !== undefined) {
      if (this.host !== undefined && abilityContext !== undefined) {
        this.host.setAbilityContext(abilityContext);
      }
      return;
    }
    this.host = new HarmonyNativeHost(cacheDir, filesDir, abilityContext);
    this.runtime = T3Runtime.create(this.host);
    preferencesStore.bind(this.runtime);
    composerDraftStore.bind(this.runtime);
  }

  getRuntime(): T3Runtime {
    return this.require();
  }

  registerPairing(input: PairingInput): Promise<string> {
    return this.require().registerPairing(input);
  }

  completeOAuthCallback(callbackUrl: string): Promise<CloudAccountView> {
    return this.require().completeCloudOAuth(callbackUrl);
  }

  openExternalUrl(url: string): Promise<void> {
    return this.require().openExternalUrl(url);
  }

  copyToClipboard(text: string): Promise<void> {
    return this.require().copyToClipboard(text);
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
    this.host = undefined;
  }

  private require(): T3Runtime {
    if (this.runtime === undefined) {
      throw new Error("T3RuntimeClient.start(cacheDir) must be called before use");
    }
    return this.runtime;
  }
}
