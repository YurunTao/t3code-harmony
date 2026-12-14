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

/** Reactive localization for relative time badges (`now`, `5m`, `2h`, `3d`, `2w`). */
export function localizeRelativeTime(raw: string): string {
  const s = raw.trim();
  if (s.length === 0 || activeLanguage() !== "zh") {
    return s;
  }
  const low = s.toLowerCase();
  if (low === "now" || low === "just now" || low === "<1m") {
    return "刚刚";
  }
  const mMin = /^(\d+)\s*m(?:\s*ago)?$/i.exec(low);
  if (mMin !== null) {
    return `${mMin[1]}分钟前`;
  }
  const mHr = /^(\d+)\s*h(?:\s*ago)?$/i.exec(low);
  if (mHr !== null) {
    return `${mHr[1]}小时前`;
  }
  const mDay = /^(\d+)\s*d(?:\s*ago)?$/i.exec(low);
  if (mDay !== null) {
    return `${mDay[1]}天前`;
  }
  const mWeek = /^(\d+)\s*w(?:\s*ago)?$/i.exec(low);
  if (mWeek !== null) {
    return `${mWeek[1]}周前`;
  }
  const mMo = /^(\d+)\s*mo(?:\s*ago)?$/i.exec(low);
  if (mMo !== null) {
    return `${mMo[1]}个月前`;
  }
  const mYr = /^(\d+)\s*y(?:\s*ago)?$/i.exec(low);
  if (mYr !== null) {
    return `${mYr[1]}年前`;
  }
  return s;
}

/** Reactive localization for environment / cloud availability phases. */
export function localizeEnvPhase(phase: string): string {
  const low = phase.trim().toLowerCase();
  if (low === "connected") return tr("Connected", "已连接");
  if (low === "connecting") return tr("Connecting…", "连接中…");
  if (low === "backoff") return tr("Reconnecting…", "重连中…");
  if (low === "blocked") return tr("Auth required", "需要验证");
  if (low === "disconnected") return tr("Disconnected", "已断开");
  if (low === "idle") return tr("Idle", "空闲");
  if (low === "online") return tr("Online", "在线");
  if (low === "offline") return tr("Offline", "离线");
  if (low === "checking") return tr("Checking…", "检测中…");
  if (low === "error") return tr("Error", "异常");
  return phase;
}

/** Reactive localization for host approval request status. */
export function localizeHostRequestStatus(status: string): string {
  const low = status.trim().toLowerCase();
  if (low === "pending") return tr("Pending", "待审批");
  if (low === "approved") return tr("Approved", "已批准");
  if (low === "rejected" || low === "denied") return tr("Rejected", "已拒绝");
  if (low === "expired") return tr("Expired", "已过期");
  return status;
}

/** Reactive localization for server-advertised reasoning effort choices (keeps unknown IDs intact). */
export function localizeEffortChoice(id: string, fallbackLabel: string): string {
  const low = id.trim().toLowerCase();
  const lbl = fallbackLabel.trim().toLowerCase();
  if (low === "none" || low === "off" || lbl === "off") return tr(fallbackLabel || "Off", "关闭");
  if (low === "minimal") return tr(fallbackLabel || "Minimal", "极低");
  if (low === "low") return tr(fallbackLabel || "Low", "低");
  if (low === "medium") return tr(fallbackLabel || "Medium", "中");
  if (low === "high") return tr(fallbackLabel || "High", "高");
  if (low === "xhigh" || lbl === "extra high") return tr(fallbackLabel || "Extra High", "超高 (xhigh)");
  if (low === "max") return tr(fallbackLabel || "Max", "最高");
  return fallbackLabel.length > 0 ? fallbackLabel : id;
}

/** Reactive localization for approval option button labels. */
export function localizeApprovalOption(decision: string, label: string): string {
  const low = label.trim().toLowerCase();
  if (low === "allow once" || (low.length === 0 && decision === "accept")) {
    return tr("Allow once", "本次允许");
  }
  if (low === "allow session" || low === "allow for session" || (low.length === 0 && decision === "acceptForSession")) {
    return tr("Allow for session", "本会话允许");
  }
  if (low === "allow always") {
    return tr("Allow always", "始终允许");
  }
  if (low === "decline" || low === "deny" || (low.length === 0 && decision === "decline")) {
    return tr("Decline", "拒绝");
  }
  if (low === "cancel" || (low.length === 0 && decision === "cancel")) {
    return tr("Cancel", "取消");
  }
  if (low === "approve") {
    return tr("Approve", "批准");
  }
  return label;
}

/** Reactive localization for plan status pills. */
export function localizePlanStatus(status: string): string {
  const low = status.trim().toLowerCase();
  if (low === "implemented") return tr("Implemented", "已执行");
  if (low === "approved") return tr("Approved", "已批准");
  if (low === "proposed" || low === "pending") return tr("Proposed", "待确认");
  if (low === "rejected" || low === "declined") return tr("Declined", "已拒绝");
  if (low === "draft") return tr("Draft", "草稿");
  return status;
}

/** Reactive localization for PR / Issue / Workflow status badges. */
export function localizeForgeState(state: string): string {
  const low = state.trim().toLowerCase();
  if (low === "open") return tr("Open", "进行中");
  if (low === "draft") return tr("Draft", "草稿");
  if (low === "merged") return tr("Merged", "已合并");
  if (low === "closed") return tr("Closed", "已关闭");
  if (low === "queued") return tr("Queued", "排队中");
  if (low === "running" || low === "in_progress") return tr("Running", "运行中");
  if (low === "success" || low === "succeeded" || low === "completed") return tr("Success", "成功");
  if (low === "failure" || low === "failed" || low === "error") return tr("Failed", "失败");
  if (low === "cancelled" || low === "canceled") return tr("Cancelled", "已取消");
  return state;
}

/** Reactive localization for provider quota limit window names. */
export function localizeUsageBucketLabel(label: string): string {
  if (activeLanguage() !== "zh") {
    return label;
  }
  const s = label.trim();
  const low = s.toLowerCase();
  if (low === "5-hour" || low === "5 hour" || low === "5h" || low === "five_hour" || low === "session") {
    return "5 小时额度";
  }
  if (low === "weekly" || low === "7-day" || low === "7 day" || low === "7d" || low === "seven_day") {
    return "每周额度";
  }
  if (low === "daily" || low === "24-hour" || low === "24h" || low === "1-day") {
    return "每日额度";
  }
  if (low === "monthly" || low === "30-day") {
    return "每月额度";
  }
  if (low === "window") {
    return "配额窗口";
  }
  if (low === "all models") {
    return "全部模型";
  }
  if (low.includes("weekly") && low.includes("sonnet")) {
    return "Sonnet 每周额度";
  }
  if (low.includes("weekly") && low.includes("opus")) {
    return "Opus 每周额度";
  }
  return s;
}

/** Reactive localization for runtime-projected tool titles, thinking headers, and activity summaries. */
export function localizeToolSummary(raw: string): string {
  const s = raw.trim();
  if (s.length === 0 || activeLanguage() !== "zh") {
    return s;
  }
  if (s === "Thinking…" || s === "Thinking...") return "思考中…";
  if (s === "Thinking") return "思考";
  if (s === "Thought") return "已思考";
  if (s === "Tool call") return "工具调用";
  if (s === "Search") return "搜索";
  if (s === "Background task completed.") return "后台任务已完成";
  if (s === "Context compacted" || s === "Context compacted.") return "上下文已压缩";
  if (s === "Model changed") return "已切换模型";

  const mThought = /^Thought\s*\((\d+)\)$/.exec(s);
  if (mThought !== null) return `已思考 (${mThought[1]})`;
  const mReadFiles = /^Read\s+(\d+)\s+files?$/.exec(s);
  if (mReadFiles !== null) return `读取了 ${mReadFiles[1]} 个文件`;
  const mEditFiles = /^Edited\s+(\d+)\s+files?$/.exec(s);
  if (mEditFiles !== null) return `编辑了 ${mEditFiles[1]} 个文件`;
  const mRanCmds = /^Ran\s+(\d+)\s+commands?$/.exec(s);
  if (mRanCmds !== null) return `执行了 ${mRanCmds[1]} 条命令`;
  const mRanSearch = /^Ran\s+(\d+)\s+search(?:es)?$/.exec(s);
  if (mRanSearch !== null) return `执行了 ${mRanSearch[1]} 次搜索`;
  const mBrowser = /^Browser\s*·\s*(\d+)\s+actions?$/.exec(s);
  if (mBrowser !== null) return `浏览器 · ${mBrowser[1]} 次操作`;
  const mAgents = /^(\d+)\s+subagents?$/.exec(s);
  if (mAgents !== null) return `${mAgents[1]} 个子智能体`;
  const mTools = /^(\d+)\s+tools?$/.exec(s);
  if (mTools !== null) return `${mTools[1]} 次工具调用`;

  if (s.startsWith("Read ")) return `读取 ${s.slice(5)}`;
  if (s.startsWith("Edit ")) return `编辑 ${s.slice(5)}`;
  if (s.startsWith("Run ")) return `执行 ${s.slice(4)}`;
  if (s.startsWith("Search ")) return `搜索 ${s.slice(7)}`;

  // Compound subtitle like "3 reads · 2 edits · 1 cmd"
  if (s.includes(" · ") || /^\d+\s+(?:reads?|edits?|cmds?|search(?:es)?|browser|agents?|tools?)$/i.test(s)) {
    const parts = s.split(" · ");
    let matchedAny = false;
    const translated: string[] = [];
    for (let i = 0; i < parts.length; i++) {
      const part = parts[i].trim();
      const mr = /^(\d+)\s+reads?$/i.exec(part);
      const me = /^(\d+)\s+edits?$/i.exec(part);
      const mc = /^(\d+)\s+cmds?$/i.exec(part);
      const ms = /^(\d+)\s+search(?:es)?$/i.exec(part);
      const mb = /^(\d+)\s+browser$/i.exec(part);
      const ma = /^(\d+)\s+agents?$/i.exec(part);
      const mt = /^(\d+)\s+tools?$/i.exec(part);
      if (mr !== null) {
        translated.push(`${mr[1]} 次读取`);
        matchedAny = true;
      } else if (me !== null) {
        translated.push(`${me[1]} 次编辑`);
        matchedAny = true;
      } else if (mc !== null) {
        translated.push(`${mc[1]} 条命令`);
        matchedAny = true;
      } else if (ms !== null) {
        translated.push(`${ms[1]} 次搜索`);
        matchedAny = true;
      } else if (mb !== null) {
        translated.push(`${mb[1]} 次浏览`);
        matchedAny = true;
      } else if (ma !== null) {
        translated.push(`${ma[1]} 个代理`);
        matchedAny = true;
      } else if (mt !== null) {
        translated.push(`${mt[1]} 个工具`);
        matchedAny = true;
      } else {
        translated.push(part);
      }
    }
    if (matchedAny) {
      return translated.join(" · ");
    }
  }
  return s;
}

/** Reactive localization for theme display names (keeps official name recognizable). */
export function localizeThemeLabel(id: string, fallback: string): string {
  if (activeLanguage() !== "zh") {
    return fallback;
  }
  if (id === "grove") return "Grove · 森林";
  if (id === "ocean") return "Ocean · 海洋";
  if (id === "ember") return "Ember · 琥珀";
  if (id === "iris") return "Iris · 鸢尾";
  return fallback;
}
