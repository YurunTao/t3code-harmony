/**
 * Official T3 Code mobile theme engine bridged to HarmonyOS ArkUI.
 *
 * Uses `@t3tools/shared/mobileTheme` & `@t3tools/shared/themePalettes` directly to convert all 6
 * official themes (`t3-code`, `t3-chat`, `grove`, `ocean`, `ember`, `iris`) from OKLCH to sRGB hex/rgba
 * and derive the exact mobile chrome, card, bubble, composer, and status colors from `apps/mobile-nitro`.
 */

import {
  DEFAULT_MOBILE_THEME_ID,
  flattenThemeColor,
  getMobileThemeColors,
  getMobileThemeVariables,
  nativeColors,
  themeColorWithAlpha,
  themeColorWithContrast,
  type MobileThemeAppearance,
} from "@t3tools/shared/mobileTheme";
import {
  BUILT_IN_THEMES,
  type ThemeAppearance,
  type ThemeColors,
} from "@t3tools/shared/themePalettes";

export interface ThemeOptionView {
  readonly id: string;
  readonly label: string;
  readonly previewLightBg: string;
  readonly previewLightAccent: string;
  readonly previewDarkBg: string;
  readonly previewDarkAccent: string;
}

export interface OhosThemePalette {
  readonly themeId: string;
  readonly appearance: ThemeAppearance;
  readonly colors: ThemeColors;
  readonly screen: string;
  readonly header: string;
  readonly headerForeground: string;
  readonly drawer: string;
  readonly drawerForeground: string;
  readonly drawerForegroundMuted: string;
  readonly drawerBorder: string;
  readonly groupedCard: string;
  readonly card: string;
  readonly cardAlt: string;
  readonly composerSurface: string;
  readonly composerBorder: string;
  readonly composerSendDisabled: string;
  readonly threadSelected: string;
  readonly threadSelectedForeground: string;
  readonly threadSelectedForegroundMuted: string;
  readonly foreground: string;
  readonly secondary: string;
  readonly tertiary: string;
  readonly muted: string;
  readonly border: string;
  readonly borderSubtle: string;
  readonly secondaryFill: string;
  readonly secondaryFillForeground: string;
  readonly subtle: string;
  readonly primary: string;
  readonly primaryForeground: string;
  readonly userBubble: string;
  readonly userBubbleForeground: string;
  readonly codeBackground: string;
  readonly codeForeground: string;
  readonly inputBackground: string;
  readonly inputBorder: string;
  readonly placeholder: string;
  readonly warningBackground: string;
  readonly warningBorder: string;
  readonly warningForeground: string;
  readonly danger: string;
  readonly dangerBackground: string;
  readonly dangerBorder: string;
  readonly done: string;
  readonly working: string;
  readonly online: string;
  readonly merged: string;
  readonly input: string;
  readonly request: string;
  readonly draft: string;
  readonly closed: string;
}

export interface ProjectMonogramView {
  readonly initial: string;
  readonly background: string;
  readonly foreground: string;
}

const FIXED_STATUS = {
  light: {
    composerSendDisabled: "#e5e5e7",
    done: "#007a55",
    working: "#0084d1",
    online: "#009966",
    merged: "#7f22fe",
    input: "#4f39f6",
    request: "#c800de",
    draft: "#bb4d00",
    closed: "#ec003f",
  },
  dark: {
    composerSendDisabled: "#2c2c2e",
    done: "#5ee9b5",
    working: "#00bcff",
    online: "#00d492",
    merged: "#a684ff",
    input: "#a3b3ff",
    request: "#f4a8ff",
    draft: "#ffd230",
    closed: "#ff637e",
  },
} as const;

const PROJECT_MONOGRAM_HEX: readonly string[] = [
  "#6b7280",
  "#ef4444",
  "#f97316",
  "#f59e0b",
  "#eab308",
  "#84cc16",
  "#22c55e",
  "#10b981",
  "#14b8a6",
  "#06b6d4",
  "#0ea5e9",
  "#3b82f6",
  "#6366f1",
  "#8b5cf6",
  "#a855f7",
  "#d946ef",
  "#ec4899",
  "#f43f5e",
];

function makeOption(id: string, label: string): ThemeOptionView {
  const light = nativeColors(getMobileThemeColors(id as never, "light"));
  const dark = nativeColors(getMobileThemeColors(id as never, "dark"));
  return {
    id,
    label,
    previewLightBg: light.canvas,
    previewLightAccent: light.accent,
    previewDarkBg: dark.canvas,
    previewDarkAccent: dark.accent,
  };
}

export const OHOS_THEME_OPTIONS: readonly ThemeOptionView[] = [
  makeOption(DEFAULT_MOBILE_THEME_ID, "T3 Code"),
  ...BUILT_IN_THEMES.map((t) => makeOption(t.id, t.label)),
];

const paletteCache = new Map<string, OhosThemePalette>();

/** Resolve any of the 6 official T3 Code themes into crisp sRGB colors for ArkUI. */
export function resolveOhosTheme(themeId: string, appearance: MobileThemeAppearance): OhosThemePalette {
  const validId = OHOS_THEME_OPTIONS.some((o) => o.id === themeId) ? themeId : DEFAULT_MOBILE_THEME_ID;
  const cacheKey = `${validId}:${appearance}`;
  const cached = paletteCache.get(cacheKey);
  if (cached !== undefined) return cached;

  const baseColors = nativeColors(getMobileThemeColors(validId as never, appearance));
  const v = getMobileThemeVariables(validId as never, appearance);
  const screen = flattenThemeColor(v["--color-screen"], appearance === "dark" ? "#0a0a0a" : "#ffffff");
  const usesDefault = validId === DEFAULT_MOBILE_THEME_ID;
  const frame = flattenThemeColor(
    themeColorWithAlpha(v[usesDefault ? "--color-row-hover" : "--color-drawer"], 1),
    screen,
  );
  const groupedCard =
    appearance === "dark"
      ? themeColorWithContrast(
          flattenThemeColor(v["--color-grouped-card"], screen),
          [screen, frame],
          1.18,
        )
      : flattenThemeColor(v["--color-grouped-card"], screen);

  const drawer = appearance === "light" && usesDefault ? frame : flattenThemeColor(v["--color-drawer"], screen);
  const selected = themeColorWithContrast(
    flattenThemeColor(v["--color-thread-selected"], drawer),
    drawer,
    1.2,
  );
  const fixed = FIXED_STATUS[appearance];

  const resolved: OhosThemePalette = {
    themeId: validId,
    appearance,
    colors: baseColors,
    screen,
    header: frame,
    headerForeground: flattenThemeColor(v["--color-drawer-foreground"], frame),
    drawer,
    drawerForeground: flattenThemeColor(v["--color-drawer-foreground"], drawer),
    drawerForegroundMuted: flattenThemeColor(v["--color-drawer-foreground-muted"], drawer),
    drawerBorder: flattenThemeColor(v["--color-drawer-border"], drawer),
    groupedCard,
    card: flattenThemeColor(v["--color-card"], screen),
    cardAlt: flattenThemeColor(v["--color-card-alt"], screen),
    composerSurface: groupedCard,
    composerBorder: flattenThemeColor(v["--color-composer-border"], screen),
    composerSendDisabled: fixed.composerSendDisabled,
    threadSelected: selected,
    threadSelectedForeground: themeColorWithContrast(
      flattenThemeColor(v["--color-thread-selected-foreground"], selected),
      selected,
    ),
    threadSelectedForegroundMuted: themeColorWithContrast(
      flattenThemeColor(v["--color-thread-selected-foreground-muted"], selected),
      selected,
    ),
    foreground: flattenThemeColor(v["--color-foreground"], screen),
    secondary: flattenThemeColor(v["--color-foreground-secondary"], screen),
    tertiary: flattenThemeColor(v["--color-foreground-tertiary"], screen),
    muted: flattenThemeColor(v["--color-foreground-muted"], screen),
    border: flattenThemeColor(v["--color-border"], screen),
    borderSubtle: flattenThemeColor(v["--color-border-subtle"], screen),
    secondaryFill: flattenThemeColor(v["--color-secondary"], screen),
    secondaryFillForeground: flattenThemeColor(v["--color-secondary-foreground"], screen),
    subtle: flattenThemeColor(v["--color-subtle"], screen),
    primary: flattenThemeColor(v["--color-primary"], screen),
    primaryForeground: flattenThemeColor(v["--color-primary-foreground"], screen),
    userBubble: flattenThemeColor(v["--color-user-bubble"], screen),
    userBubbleForeground: flattenThemeColor(v["--color-user-bubble-foreground"], screen),
    codeBackground: flattenThemeColor(v["--color-md-code-bg"], screen),
    codeForeground: baseColors.codeForeground,
    inputBackground: flattenThemeColor(v["--color-input"], screen),
    inputBorder: flattenThemeColor(v["--color-input-border"], screen),
    placeholder: flattenThemeColor(v["--color-placeholder"], screen),
    warningBackground: flattenThemeColor(v["--color-warning"], screen),
    warningBorder: flattenThemeColor(v["--color-warning-border"], screen),
    warningForeground: flattenThemeColor(v["--color-warning-foreground"], screen),
    danger: flattenThemeColor(v["--color-danger-foreground"], screen),
    dangerBackground: flattenThemeColor(v["--color-danger"], screen),
    dangerBorder: flattenThemeColor(v["--color-danger-border"], screen),
    done: fixed.done,
    working: fixed.working,
    online: fixed.online,
    merged: fixed.merged,
    input: fixed.input,
    request: fixed.request,
    draft: fixed.draft,
    closed: fixed.closed,
  };

  paletteCache.set(cacheKey, resolved);
  return resolved;
}

/** Deterministic colored project avatar badge matching official `projectChipColors`. */
export function projectMonogram(title: string): ProjectMonogramView {
  const clean = title.trim();
  const seed = (clean.length > 0 ? clean : "project").toLowerCase();
  let hash = 0;
  for (let i = 0; i < seed.length; i++) {
    hash = (hash * 31 + seed.charCodeAt(i)) % PROJECT_MONOGRAM_HEX.length;
  }
  const fg = PROJECT_MONOGRAM_HEX[Math.abs(hash) % PROJECT_MONOGRAM_HEX.length] ?? "#3b82f6";
  const firstChar = clean.length > 0 ? clean[0].toUpperCase() : "P";
  return {
    initial: firstChar,
    foreground: fg,
    background: `${fg}26`,
  };
}
