/**
 * Reactive localization helper backed by `preferencesStore.language`.
 *
 * Every call reads `@Trace preferencesStore.language`, so ArkUI V2 components calling `tr(...)`
 * re-render instantaneously when the user changes Language in Settings -> General.
 */

import { i18n } from "@kit.LocalizationKit";
import { preferencesStore } from "./Preferences.ets";

export type ResolvedLang = "en" | "zh" | "ja" | "ko";

let cachedSystemLang: ResolvedLang | null = null;

function detectSystemLanguage(): ResolvedLang {
  if (cachedSystemLang !== null) {
    return cachedSystemLang;
  }
  try {
    const raw = i18n.System.getSystemLanguage().toLowerCase();
    if (raw.startsWith("zh")) {
      cachedSystemLang = "zh";
    } else if (raw.startsWith("ja")) {
      cachedSystemLang = "ja";
    } else if (raw.startsWith("ko")) {
      cachedSystemLang = "ko";
    } else {
      cachedSystemLang = "en";
    }
  } catch {
    cachedSystemLang = "en";
  }
  return cachedSystemLang;
}

export function activeLanguage(): ResolvedLang {
  const pref = preferencesStore.language;
  if (pref === "zh-CN" || pref === "zh") {
    return "zh";
  }
  if (pref === "ja") {
    return "ja";
  }
  if (pref === "ko") {
    return "ko";
  }
  if (pref === "en") {
    return "en";
  }
  return detectSystemLanguage();
}

export function tr(en: string, zh: string, ja?: string, ko?: string): string {
  const lang = activeLanguage();
  if (lang === "zh") {
    return zh;
  }
  if (lang === "ja" && ja !== undefined && ja.length > 0) {
    return ja;
  }
  if (lang === "ko" && ko !== undefined && ko.length > 0) {
    return ko;
  }
  return en;
}

/** Format an ISO timestamp honoring `preferencesStore.timestampFormat` (`locale` / `12-hour` / `24-hour`). */
export function formatDisplayTimestamp(iso: string, fallback: string): string {
  const fmt = preferencesStore.timestampFormat;
  if (iso.length === 0) {
    return fallback;
  }
  const ms = Date.parse(iso);
  if (!Number.isFinite(ms)) {
    return fallback;
  }
  const d = new Date(ms);
  const now = new Date();
  const sameDay =
    d.getFullYear() === now.getFullYear() &&
    d.getMonth() === now.getMonth() &&
    d.getDate() === now.getDate();
  const pad2 = (n: number): string => (n < 10 ? `0${n}` : `${n}`);
  let timePart = "";
  if (fmt === "12-hour") {
    const rawH = d.getHours();
    const suffix = rawH >= 12 ? "PM" : "AM";
    const h12 = rawH % 12 === 0 ? 12 : rawH % 12;
    timePart = `${h12}:${pad2(d.getMinutes())} ${suffix}`;
  } else {
    timePart = `${pad2(d.getHours())}:${pad2(d.getMinutes())}`;
  }
  if (sameDay) {
    return timePart;
  }
  return `${d.getMonth() + 1}/${d.getDate()} ${timePart}`;
}
