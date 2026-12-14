/**
 * Application entry. Owns the runtime lifecycle: starts the bundled client runtime against this
 * ability's el2 sandbox & UIAbilityContext (for system browser OAuth and clipboard), syncs real
 * window width & system dark mode into `breakpointStore` / `themeStore`, routes incoming pairing
 * and Clerk OAuth deep links, and disposes cleanly on destroy.
 */

import { AbilityConstant, Configuration, ConfigurationConstant, UIAbility, Want } from "@kit.AbilityKit";
import { display, KeyboardAvoidMode, window } from "@kit.ArkUI";
import { hilog } from "@kit.PerformanceAnalysisKit";
import { AppStateManager, T3RuntimeClient, themeStore } from "t3runtime";
import { breakpointStore } from "uikit";

const LOG_DOMAIN = 0x5433;
const LOG_TAG = "T3Code";

export default class EntryAbility extends UIAbility {
  private mainWindow: window.Window | undefined = undefined;
  private contentLoaded: boolean = false;
  private lastDarkBar: boolean = true;
  private lastWindowBg: string = "#000000";

  onCreate(want: Want, _launchParam: AbilityConstant.LaunchParam): void {
    T3RuntimeClient.shared().start(this.context.cacheDir, this.context.filesDir, this.context);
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
    windowStage.loadContent("pages/Index", (err) => {
      if (err.code) {
        hilog.error(LOG_DOMAIN, LOG_TAG, "Failed to load content: %{public}s", JSON.stringify(err));
        return;
      }
      this.contentLoaded = true;
      let win: window.Window | undefined = undefined;
      try {
        win = windowStage.getMainWindowSync();
      } catch (winErr) {
        hilog.error(LOG_DOMAIN, LOG_TAG, "getMainWindowSync failed: %{public}s", String(winErr));
        return;
      }
      this.mainWindow = win;
      try {
        win.getUIContext().setKeyboardAvoidMode(KeyboardAvoidMode.RESIZE);
      } catch (kbErr) {
        hilog.warn(LOG_DOMAIN, LOG_TAG, "Failed to set KeyboardAvoidMode.RESIZE: %{public}s", String(kbErr));
      }
      breakpointStore.registerSystemBarHandler((isDark: boolean, bgColor: string) => {
        this.applySystemBar(win as window.Window, isDark, bgColor);
      });
      this.enableImmersiveEdgeToEdge(win);
      this.syncWindowWidth(win);
      this.syncSafeArea(win);
      try {
        win.on("windowSizeChange", (size: window.Size) => {
          this.updateBreakpointFromPx(win as window.Window, size.width);
          this.syncSafeArea(win as window.Window);
        });
      } catch (sizeErr) {
        hilog.warn(LOG_DOMAIN, LOG_TAG, "Failed to listen windowSizeChange: %{public}s", String(sizeErr));
      }
      try {
        win.on("avoidAreaChange", () => {
          this.syncSafeArea(win as window.Window);
        });
      } catch (avoidErr) {
        hilog.warn(LOG_DOMAIN, LOG_TAG, "Failed to listen avoidAreaChange: %{public}s", String(avoidErr));
      }
    });
  }

  onWindowStageDestroy(): void {
    breakpointStore.registerSystemBarHandler(null);
    this.contentLoaded = false;
    if (this.mainWindow !== undefined) {
      try {
        this.mainWindow.off("windowSizeChange");
      } catch {
        // ignore
      }
      try {
        this.mainWindow.off("avoidAreaChange");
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

  /**
   * Native HarmonyOS NEXT immersive edge-to-edge layout:
   * extends the ArkUI viewport behind the status bar, camera cutout, and bottom navigation pill
   * while `syncSafeArea()` publishes exact vp avoid insets to `breakpointStore`.
   */
  private enableImmersiveEdgeToEdge(win: window.Window): void {
    try {
      win.setImmersiveModeEnabledState(true);
    } catch (err) {
      hilog.warn(LOG_DOMAIN, LOG_TAG, "setImmersiveModeEnabledState failed: %{public}s", String(err));
    }
    win
      .setWindowLayoutFullScreen(true)
      .then(() => {
        this.syncSafeArea(win);
        this.applySystemBar(win, this.lastDarkBar, this.lastWindowBg);
        hilog.info(
          LOG_DOMAIN,
          LOG_TAG,
          "Immersive fullscreen active: top=%{public}dvp bottom=%{public}dvp left=%{public}dvp right=%{public}dvp",
          breakpointStore.topInsetVp,
          breakpointStore.bottomInsetVp,
          breakpointStore.leftInsetVp,
          breakpointStore.rightInsetVp,
        );
      })
      .catch((err: Error) => {
        hilog.warn(LOG_DOMAIN, LOG_TAG, "setWindowLayoutFullScreen failed: %{public}s", String(err));
      });
    this.applySystemBar(win, this.lastDarkBar, this.lastWindowBg);
  }

  private applySystemBar(win: window.Window, isDark: boolean, bgColor: string): void {
    this.lastDarkBar = isDark;
    this.lastWindowBg = bgColor;
    const contentColor = isDark ? "#E5FFFFFF" : "#E5000000";
    win
      .setWindowSystemBarProperties({
        statusBarColor: "#00000000",
        navigationBarColor: "#00000000",
        statusBarContentColor: contentColor,
        navigationBarContentColor: contentColor,
      })
      .catch((err: Error) => {
        hilog.warn(LOG_DOMAIN, LOG_TAG, "setWindowSystemBarProperties failed: %{public}s", String(err));
      });
    if (this.contentLoaded && bgColor.length > 0) {
      try {
        win.setWindowBackgroundColor(bgColor);
      } catch (err) {
        hilog.warn(LOG_DOMAIN, LOG_TAG, "setWindowBackgroundColor failed: %{public}s", String(err));
      }
    }
  }

  private pxToVp(win: window.Window, px: number): number {
    if (px <= 0) {
      return 0;
    }
    try {
      const uiContext = win.getUIContext();
      return uiContext.px2vp(px);
    } catch {
      try {
        const density = display.getDefaultDisplaySync().densityPixels;
        return density > 0 ? px / density : Math.round(px / 3);
      } catch {
        return Math.round(px / 3);
      }
    }
  }

  private syncSafeArea(win: window.Window): void {
    try {
      const sysArea = win.getWindowAvoidArea(window.AvoidAreaType.TYPE_SYSTEM);
      const navArea = win.getWindowAvoidArea(window.AvoidAreaType.TYPE_NAVIGATION_INDICATOR);
      const cutoutArea = win.getWindowAvoidArea(window.AvoidAreaType.TYPE_CUTOUT);
      const kbArea = win.getWindowAvoidArea(window.AvoidAreaType.TYPE_KEYBOARD);

      const topPx = Math.max(sysArea.topRect.height, cutoutArea.topRect.height);
      const bottomPx = Math.max(sysArea.bottomRect.height, navArea.bottomRect.height, cutoutArea.bottomRect.height);
      const leftPx = Math.max(sysArea.leftRect.width, cutoutArea.leftRect.width);
      const rightPx = Math.max(sysArea.rightRect.width, cutoutArea.rightRect.width);
      const keyboardVisible = kbArea.bottomRect.height > 0;

      breakpointStore.updateSafeArea(
        this.pxToVp(win, topPx),
        this.pxToVp(win, bottomPx),
        this.pxToVp(win, leftPx),
        this.pxToVp(win, rightPx),
        keyboardVisible,
      );
    } catch (err) {
      hilog.warn(LOG_DOMAIN, LOG_TAG, "Failed to sync avoid area: %{public}s", String(err));
    }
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
    if (widthPx <= 0) {
      return;
    }
    const widthVp = this.pxToVp(win, widthPx);
    if (widthVp > 0) {
      breakpointStore.update(widthVp);
    }
  }

  private handleIncomingWant(want: Want): void {
    const uri = want.uri;
    if (uri === undefined || uri.length === 0) {
      return;
    }
    hilog.info(LOG_DOMAIN, LOG_TAG, "Incoming Want URI: %{public}s", uri.slice(0, 140));
    if (
      uri.includes("rotating_token_nonce") ||
      uri.includes("created_session_id") ||
      uri.includes("://callback") ||
      uri.includes("://oauth-callback")
    ) {
      T3RuntimeClient.shared()
        .completeOAuthCallback(uri)
        .then(() => {
          hilog.info(LOG_DOMAIN, LOG_TAG, "T3 Connect OAuth callback completed successfully.");
        })
        .catch((err: Error) => {
          hilog.error(LOG_DOMAIN, LOG_TAG, "T3 Connect OAuth callback failed: %{public}s", err?.message ?? String(err));
        });
      return;
    }
    if (uri.startsWith("t3code://pair")) {
      T3RuntimeClient.shared()
        .registerPairing({ pairingUrl: uri })
        .catch((err: Error) => {
          hilog.error(LOG_DOMAIN, LOG_TAG, "Deep-link pairing failed: %{public}s", err?.message ?? String(err));
        });
    }
  }
}
