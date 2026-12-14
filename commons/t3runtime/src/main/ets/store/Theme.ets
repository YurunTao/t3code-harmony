/**
 * Theme store — ArkUI V2 reactive design tokens backed by the official T3 Code mobile theme engine.
 *
 * Supports:
 *  - Appearance mode: System / Light / Dark
 *  - All 6 official T3 Code themes (`t3-code`, `t3-chat`, `grove`, `ocean`, `ember`, `iris`) with
 *    exact OKLCH -> sRGB conversion from `@t3tools/shared/mobileTheme`
 *  - Text size scaling (Compact 14 / Default 15 / Large 17)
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
  @Trace themeId: string = "t3-code";
  @Trace textSize: TextSizePreset = "default";

  private systemDark: boolean = false;

  readonly options: readonly ThemeOptionView[] = OHOS_THEME_OPTIONS;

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
    const resolved = resolveOhosTheme(this.themeId, next);
    this.appearance = next;
    this.palette = resolved;
    this.colors = resolved.colors;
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

  setThemeId(id: string): void {
    if (this.themeId === id) {
      return;
    }
    this.themeId = id;
    this.apply();
  }

  setTextSize(preset: TextSizePreset): void {
    this.textSize = preset;
  }

  get bodyFontSize(): number {
    if (this.textSize === "compact") {
      return 14;
    }
    if (this.textSize === "large") {
      return 17;
    }
    return 15;
  }

  get codeFontSize(): number {
    return this.bodyFontSize - 2;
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
