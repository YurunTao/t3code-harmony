/**
 * Theme store — ArkUI V2 reactive design tokens backed by the official T3 Code mobile theme engine.
 *
 * Supports:
 *  - Appearance mode: System / Light / Dark
 *  - All 6 official T3 Code themes (`t3-code`, `t3-chat`, `grove`, `ocean`, `ember`, `iris`) with
 *    independent Light & Dark theme choices and exact OKLCH -> sRGB conversion
 *  - Fine-grained typography sizes (Text 12–20pt, Code 10–18pt, Terminal 8–20pt)
 */

import {
  OHOS_THEME_OPTIONS,
  resolveOhosTheme,
  type OhosThemePalette,
  type ThemeAppearance,
  type ThemeColors,
  type ThemeOptionView,
} from "../../js/t3runtime.js";

export type { OhosThemePalette, ThemeAppearance, ThemeColors, ThemeOptionView };

export type ColorSchemePreference = "system" | "light" | "dark";
export type TextSizePreset = "compact" | "default" | "large";

@ObservedV2
export class ThemeStore {
  @Trace palette: OhosThemePalette = resolveOhosTheme("t3-code", "dark");
  @Trace colors: ThemeColors = resolveOhosTheme("t3-code", "dark").colors;
  @Trace appearance: ThemeAppearance = "dark";
  @Trace preference: ColorSchemePreference = "system";
  @Trace lightThemeId: string = "t3-code";
  @Trace darkThemeId: string = "t3-code";
  @Trace themeId: string = "t3-code";
  @Trace textSize: TextSizePreset = "default";
  @Trace baseFontSizePt: number = 15;
  @Trace customCodeFontSizePt: number = 0; // 0 = derive from baseFontSizePt - 2
  @Trace customTerminalFontSizePt: number = 0; // 0 = default 12

  private systemDark: boolean = false;
  private themeListeners: Array<() => void> = [];

  readonly options: readonly ThemeOptionView[] = OHOS_THEME_OPTIONS;

  onThemeChange(listener: () => void): () => void {
    this.themeListeners.push(listener);
    return (): void => {
      const idx = this.themeListeners.indexOf(listener);
      if (idx >= 0) {
        this.themeListeners.splice(idx, 1);
      }
    };
  }

  private resolveAppearance(): ThemeAppearance {
    if (this.preference === "light") {
      return "light";
    }
    if (this.preference === "dark") {
      return "dark";
    }
    return this.systemDark ? "dark" : "light";
  }

  private apply(): void {
    const next = this.resolveAppearance();
    const activeId = next === "dark" ? this.darkThemeId : this.lightThemeId;
    const resolved = resolveOhosTheme(activeId, next);
    this.appearance = next;
    this.themeId = activeId;
    this.palette = resolved;
    this.colors = resolved.colors;
    for (let i = 0; i < this.themeListeners.length; i++) {
      this.themeListeners[i]();
    }
  }

  initSystem(isDark: boolean): void {
    this.systemDark = isDark;
    this.apply();
  }

  setSystemDark(isDark: boolean): void {
    if (this.systemDark === isDark) {
      return;
    }
    this.systemDark = isDark;
    if (this.preference === "system") {
      this.apply();
    }
  }

  setPreference(preference: ColorSchemePreference): void {
    if (this.preference === preference) {
      return;
    }
    this.preference = preference;
    this.apply();
  }

  /** Sets both Light & Dark theme IDs together (tapping the card body). */
  setThemeId(id: string): void {
    this.lightThemeId = id;
    this.darkThemeId = id;
    this.apply();
  }

  setLightThemeId(id: string): void {
    this.lightThemeId = id;
    this.apply();
  }

  setDarkThemeId(id: string): void {
    this.darkThemeId = id;
    this.apply();
  }

  setTextSize(preset: TextSizePreset): void {
    this.textSize = preset;
    if (preset === "compact") {
      this.baseFontSizePt = 14;
    } else if (preset === "large") {
      this.baseFontSizePt = 17;
    } else {
      this.baseFontSizePt = 15;
    }
  }

  setBaseFontSize(pt: number): void {
    const clamped = Math.max(12, Math.min(20, Math.round(pt)));
    this.baseFontSizePt = clamped;
    this.textSize = clamped <= 14 ? "compact" : clamped >= 17 ? "large" : "default";
  }

  setCustomCodeFontSize(pt: number): void {
    this.customCodeFontSizePt = pt <= 0 ? 0 : Math.max(10, Math.min(18, Math.round(pt)));
  }

  setCustomTerminalFontSize(pt: number): void {
    this.customTerminalFontSizePt = pt <= 0 ? 0 : Math.max(8, Math.min(20, Math.round(pt)));
  }

  get bodyFontSize(): number {
    return this.baseFontSizePt;
  }

  get codeFontSize(): number {
    if (this.customCodeFontSizePt > 0) {
      return this.customCodeFontSizePt;
    }
    return Math.max(10, this.baseFontSizePt - 2);
  }

  get terminalFontSize(): number {
    if (this.customTerminalFontSizePt > 0) {
      return this.customTerminalFontSizePt;
    }
    return 12;
  }

  /** Shorthand for the official mobile theme token set. */
  get p(): OhosThemePalette {
    return this.palette;
  }

  /** Backwards-compatible role accessors mapped onto the active official palette. */
  get canvas(): string {
    return this.palette.screen;
  }

  get surface(): string {
    return this.palette.card;
  }

  get text(): string {
    return this.palette.foreground;
  }

  get textMuted(): string {
    return this.palette.muted;
  }

  get accent(): string {
    return this.palette.primary;
  }

  get border(): string {
    return this.palette.border;
  }

  get error(): string {
    return this.palette.danger;
  }
}

export const themeStore: ThemeStore = new ThemeStore();
