/**
 * Application entry. Owns the runtime lifecycle: starts the bundled client runtime against this
 * ability's el2 sandbox, syncs real window width & system dark mode into `breakpointStore` /
 * `themeStore`, drives foreground/background state into `AppStateManager`, and disposes on destroy.
 */

import { AbilityConstant, Configuration, ConfigurationConstant, UIAbility, Want } from "@kit.AbilityKit";
import { window } from "@kit.ArkUI";
import { hilog } from "@kit.PerformanceAnalysisKit";
import { AppStateManager, T3RuntimeClient, themeStore } from "t3runtime";
import { breakpointStore } from "uikit";

const LOG_DOMAIN = 0x5433;
const LOG_TAG = "T3Code";

export default class EntryAbility extends UIAbility {
  private mainWindow: window.Window | undefined = undefined;

  onCreate(want: Want, _launchParam: AbilityConstant.LaunchParam): void {
    T3RuntimeClient.shared().start(this.context.cacheDir, this.context.filesDir);
    AppStateManager.set("active");
    themeStore.initSystem(this.context.config.colorMode === ConfigurationConstant.ColorMode.COLOR_MODE_DARK);
    this.handleIncomingWant(want);
  }

  onNewWant(want: Want, _launchParam: AbilityConstant.LaunchParam): void {
    this.handleIncomingWant(want);
  }

  onConfigurationUpdate(newConfig: Configuration): void {
    themeStore.initSystem(newConfig.colorMode === ConfigurationConstant.ColorMode.COLOR_MODE_DARK);
  }

  onWindowStageCreate(windowStage: window.WindowStage): void {
    windowStage.getMainWindow((winErr, win) => {
      if (!winErr && win !== undefined) {
        this.mainWindow = win;
        this.syncWindowWidth(win);
        try {
          win.on("windowSizeChange", (size: window.Size) => {
            this.updateBreakpointFromPx(win, size.width);
          });
        } catch (err) {
          hilog.warn(LOG_DOMAIN, LOG_TAG, "Failed to listen windowSizeChange: %{public}s", String(err));
        }
      }
    });

    windowStage.loadContent("pages/Index", (err) => {
      if (err.code) {
        hilog.error(LOG_DOMAIN, LOG_TAG, "Failed to load content: %{public}s", JSON.stringify(err));
        return;
      }
    });
  }

  onWindowStageDestroy(): void {
    if (this.mainWindow !== undefined) {
      try {
        this.mainWindow.off("windowSizeChange");
      } catch {
        // ignore
      }
      this.mainWindow = undefined;
    }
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

  private syncWindowWidth(win: window.Window): void {
    try {
      const rect = win.getWindowProperties().windowRect;
      this.updateBreakpointFromPx(win, rect.width);
    } catch (err) {
      hilog.warn(LOG_DOMAIN, LOG_TAG, "Failed to read initial window width: %{public}s", String(err));
    }
  }

  private updateBreakpointFromPx(win: window.Window, widthPx: number): void {
    try {
      const uiContext = win.getUIContext();
      const widthVp = uiContext.px2vp(widthPx);
      breakpointStore.update(widthVp);
    } catch {
      // Fallback before UIContext is attached; typical 3x density approximation until first resize.
      breakpointStore.update(Math.round(widthPx / 3));
    }
  }

  private handleIncomingWant(want: Want): void {
    const uri = want.uri;
    if (uri !== undefined && uri.startsWith("t3code://pair")) {
      T3RuntimeClient.shared().registerPairing({ pairingUrl: uri }).catch((err: Error) => {
        hilog.error(LOG_DOMAIN, LOG_TAG, "Deep-link pairing failed: %{public}s", err?.message ?? String(err));
      });
    }
  }
}
