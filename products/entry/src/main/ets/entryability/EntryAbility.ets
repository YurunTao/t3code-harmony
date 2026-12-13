/**
 * Application entry. Owns the runtime lifecycle: starts the bundled client runtime against this
 * ability's cache directory, drives foreground/background state into `AppStateManager` (which the native
 * host reads for reconnect wakeups), and disposes the runtime on destroy.
 */

import { AbilityConstant, UIAbility, Want } from "@kit.AbilityKit";
import { window } from "@kit.ArkUI";
import { hilog } from "@kit.PerformanceAnalysisKit";
import { AppStateManager, T3RuntimeClient } from "t3runtime";

const LOG_DOMAIN = 0x5433;
const LOG_TAG = "T3Code";

export default class EntryAbility extends UIAbility {
  onCreate(want: Want, launchParam: AbilityConstant.LaunchParam): void {
    // `cacheDir` is the el2 sandbox root the native host writes shell/thread/query snapshots under.
    T3RuntimeClient.shared().start(this.context.cacheDir);
    AppStateManager.set("active");
  }

  onWindowStageCreate(windowStage: window.WindowStage): void {
    windowStage.loadContent("pages/Index", (err) => {
      if (err.code) {
        hilog.error(LOG_DOMAIN, LOG_TAG, "Failed to load content: %{public}s", JSON.stringify(err));
        return;
      }
    });
  }

  onForeground(): void {
    AppStateManager.set("active");
  }

  onBackground(): void {
    AppStateManager.set("background");
  }

  onDestroy(): void {
    void T3RuntimeClient.shared().dispose();
  }
}
