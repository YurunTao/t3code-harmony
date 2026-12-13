/**
 * Theme store — ArkUI V2 reactive design tokens.
 *
 * The palette lives in the bundle (synced from `shared/themePalettes`), so this store reads the
 * hex `t3-code` light/dark colors rather than duplicating them. ArkUI renders hex directly; the
 * five oklch built-in themes would need a color-conversion step before use here (Phase 4+).
 *
 * `preference` follows the plan's system/light/dark switch; `systemDark` is driven by the entry
 * ability from the system color-mode setting.
 */

import {
  T3_CODE_DARK_THEME_COLORS,
  T3_CODE_LIGHT_THEME_COLORS,
  type ThemeAppearance,
  type ThemeColors,
} from "../../js/t3runtime.js";

export type { ThemeAppearance, ThemeColors };

export type ColorSchemePreference = "system" | "light" | "dark";

@ObservedV2
export class ThemeStore {
  /** The active role→color map components bind to. */
  @Trace colors: ThemeColors = T3_CODE_LIGHT_THEME_COLORS;

  /** The resolved appearance behind `colors` ("light" | "dark"). */
  @Trace appearance: ThemeAppearance = "light";

  /** User choice; "system" defers to `systemDark`. */
  @Trace preference: ColorSchemePreference = "system";

  /** Mirrors the system color mode; set by the entry ability. */
  private systemDark: boolean = false;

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
    this.appearance = next;
    this.colors = next === "dark" ? T3_CODE_DARK_THEME_COLORS : T3_CODE_LIGHT_THEME_COLORS;
  }

  /** Call once at startup to sync with the current system color mode. */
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

  /** Convenience accessors for the most common roles. */
  get canvas(): string {
    return this.colors.canvas;
  }

  get surface(): string {
    return this.colors.surface;
  }

  get text(): string {
    return this.colors.text;
  }

  get textMuted(): string {
    return this.colors.textMuted;
  }

  get accent(): string {
    return this.colors.accent;
  }

  get border(): string {
    return this.colors.border;
  }

  get error(): string {
    return this.colors.error;
  }
}

/** App-wide singleton. */
export const themeStore: ThemeStore = new ThemeStore();
