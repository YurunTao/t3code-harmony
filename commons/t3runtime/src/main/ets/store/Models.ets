/**
 * Typed view-models for the shell snapshot (`ShellSnapshot.snapshotJson`) aligned with the official
 * T3 Code mobile client: project monograms, rich thread status (`running`, `approval`, `user_input`,
 * `error`, `settled`, `archived`, `idle`), relative timestamps, branch & model badges, and PR badges.
 */

import { projectMonogram } from "../../js/t3runtime.js";

export interface ProjectRow {
  readonly id: string;
  readonly title: string;
  readonly workspaceRoot: string;
  readonly monogramInitial: string;
  readonly monogramBg: string;
  readonly monogramFg: string;
}

export type ThreadStatus =
  | "idle"
  | "preparing"
  | "queued"
  | "running"
  | "waiting"
  | "approval"
  | "user_input"
  | "error"
  | "settled"
  | "archived"
  | "unknown";

export interface ThreadRow {
  readonly id: string;
  readonly title: string;
  readonly projectId: string;
  readonly branch: string;
  readonly worktreePath: string;
  readonly status: ThreadStatus;
  readonly updatedAt: string;
  readonly relativeTime: string;
  readonly pinned: boolean;
  readonly unread: boolean;
  readonly settled: boolean;
  readonly archived: boolean;
  readonly modelName: string;
  readonly providerDriver: string;
  readonly prNumber: number;
  readonly prState: string;
  readonly prUrl: string;
}

export interface ParsedShell {
  readonly status: string;
  readonly generation: number;
  readonly projects: ProjectRow[];
  readonly threads: ThreadRow[];
  readonly error: string | null;
}

export interface ParsedThread {
  readonly id: string;
  readonly title: string;
  readonly items: ThreadItem[];
}

export type ThreadItemKind = "user" | "assistant" | "tool" | "plan" | "system" | "unknown";

export interface ThreadItem {
  readonly id: string;
  readonly kind: ThreadItemKind;
  readonly text: string;
  readonly createdAt: string;
  readonly awaitingInput: boolean;
}

type JsonRecord = Record<string, Object>;

const BUSY_STATUSES: ReadonlySet<string> = new Set([
  "preparing",
  "queued",
  "running",
  "waiting",
]);

function asRecord(value: Object | null | undefined): JsonRecord {
  if (value !== null && value !== undefined && typeof value === "object" && !Array.isArray(value)) {
    return value as JsonRecord;
  }
  return {};
}

function asArray(value: Object | null | undefined): Object[] {
  if (Array.isArray(value)) {
    return value as Object[];
  }
  return [];
}

function firstString(record: JsonRecord, keys: string[]): string {
  for (let i = 0; i < keys.length; i++) {
    const value = record[keys[i]];
    if (typeof value === "string" && value.length > 0) {
      return value;
    }
  }
  return "";
}

function asNumber(value: Object | null | undefined): number {
  if (typeof value === "number" && Number.isFinite(value)) {
    return value;
  }
  return 0;
}

export function formatRelativeTime(iso: string): string {
  if (iso.length === 0) {
    return "";
  }
  const ms = Date.parse(iso);
  if (!Number.isFinite(ms)) {
    return "";
  }
  const diffSec = Math.max(0, Math.floor((Date.now() - ms) / 1000));
  if (diffSec < 60) {
    return "now";
  }
  const diffMin = Math.floor(diffSec / 60);
  if (diffMin < 60) {
    return `${diffMin}m`;
  }
  const diffHr = Math.floor(diffMin / 60);
  if (diffHr < 24) {
    return `${diffHr}h`;
  }
  const diffDay = Math.floor(diffHr / 24);
  if (diffDay < 7) {
    return `${diffDay}d`;
  }
  const d = new Date(ms);
  return `${d.getMonth() + 1}/${d.getDate()}`;
}

function shortenModel(raw: string): string {
  if (raw.length === 0) {
    return "";
  }
  const slash = raw.lastIndexOf("/");
  const clean = slash >= 0 ? raw.slice(slash + 1) : raw;
  return clean.replace(/^claude-/, "Claude ").replace(/^gpt-/, "GPT-").replace(/^gemini-/, "Gemini ");
}

function normalizeThreadStatus(raw: string, hasError: boolean, settled: boolean, archived: boolean): ThreadStatus {
  if (archived) {
    return "archived";
  }
  const lowered = raw.toLowerCase();
  if (BUSY_STATUSES.has(lowered)) {
    return lowered as ThreadStatus;
  }
  if (lowered === "failed" || lowered === "error" || hasError) {
    return "error";
  }
  if (settled || lowered === "settled") {
    return "settled";
  }
  return "idle";
}

function parseProject(value: Object): ProjectRow | null {
  const record = asRecord(value);
  const id = firstString(record, ["id", "projectId"]);
  if (id.length === 0) {
    return null;
  }
  const title = firstString(record, ["title", "name", "label"]);
  const displayTitle = title.length > 0 ? title : id;
  const mono = projectMonogram(displayTitle);
  return {
    id,
    title: displayTitle,
    workspaceRoot: firstString(record, ["workspaceRoot", "root", "path"]),
    monogramInitial: mono.initial,
    monogramBg: mono.background,
    monogramFg: mono.foreground,
  };
}

function parseThreadRow(value: Object): ThreadRow | null {
  const record = asRecord(value);
  const id = firstString(record, ["id", "threadId"]);
  if (id.length === 0) {
    return null;
  }
  const settledAt = record["settledAt"];
  const archivedAt = record["archivedAt"];
  const settled = typeof settledAt === "string" && settledAt.length > 0;
  const archived = record["archived"] === true || (typeof archivedAt === "string" && archivedAt.length > 0);
  const pendingApprovalCount = asNumber(record["pendingApprovalCount"]);
  const pendingUserInputCount = asNumber(record["pendingUserInputCount"]);
  const hasError = record["hasError"] === true || firstString(record, ["lastError"]).length > 0;

  let rawStatus = firstString(record, ["latestRunStatus", "status", "state", "phase"]);
  let status = normalizeThreadStatus(rawStatus, hasError, settled, archived);
  if (pendingApprovalCount > 0 || record["hasPendingApproval"] === true) {
    status = "approval";
  } else if (pendingUserInputCount > 0 || record["hasPendingUserInput"] === true) {
    status = "user_input";
  }

  const title = firstString(record, ["title", "name"]);
  const pinnedAt = record["pinnedAt"];
  const pinned = record["pinned"] === true || (typeof pinnedAt === "string" && pinnedAt.length > 0);
  const updatedAt = firstString(record, ["updatedAt", "updated", "createdAt"]);

  const modelSel = asRecord(record["modelSelection"]);
  const modelName = shortenModel(firstString(modelSel, ["model"]));
  const providerDriver = firstString(modelSel, ["provider"]);

  let prNumber = 0;
  let prState = "";
  let prUrl = "";
  const linkedPr = asRecord(record["linkedPullRequest"]);
  if (asNumber(linkedPr["number"]) > 0) {
    prNumber = asNumber(linkedPr["number"]);
    prState = firstString(linkedPr, ["state"]);
    prUrl = firstString(linkedPr, ["url"]);
  } else {
    const linkedPrs = asArray(record["linkedPullRequests"]);
    if (linkedPrs.length > 0) {
      const firstPr = asRecord(linkedPrs[0]);
      prNumber = asNumber(firstPr["number"]);
      prState = firstString(firstPr, ["state"]);
      prUrl = firstString(firstPr, ["url"]);
    }
  }

  const lastVisited = firstString(record, ["lastVisitedAt"]);
  const completedAt = firstString(record, ["latestRunCompletedAt"]);
  const unread =
    record["unread"] === true ||
    record["markedUnread"] === true ||
    (completedAt.length > 0 && lastVisited.length > 0 && completedAt > lastVisited);

  return {
    id,
    title: title.length > 0 ? title : "Untitled",
    projectId: firstString(record, ["projectId", "project"]),
    branch: firstString(record, ["branch"]),
    worktreePath: firstString(record, ["worktreePath"]),
    status,
    updatedAt,
    relativeTime: formatRelativeTime(updatedAt),
    pinned,
    unread,
    settled,
    archived,
    modelName,
    providerDriver,
    prNumber,
    prState,
    prUrl,
  };
}

export function parseShell(snapshotJson: string | null, status: string, generation: number): ParsedShell {
  if (snapshotJson === null || snapshotJson.length === 0) {
    return { status, generation, projects: [], threads: [], error: null };
  }
  try {
    const root = asRecord(JSON.parse(snapshotJson) as Object);
    const projectsRaw = asArray(root["projects"]);
    const threadsRaw = asArray(root["threads"]);
    const projects: ProjectRow[] = [];
    for (let i = 0; i < projectsRaw.length; i++) {
      const parsed = parseProject(projectsRaw[i]);
      if (parsed !== null) {
        projects.push(parsed);
      }
    }
    const threads: ThreadRow[] = [];
    for (let i = 0; i < threadsRaw.length; i++) {
      const parsed = parseThreadRow(threadsRaw[i]);
      if (parsed !== null) {
        threads.push(parsed);
      }
    }
    return { status, generation, projects, threads, error: null };
  } catch {
    return { status, generation, projects: [], threads: [], error: "Could not parse shell snapshot." };
  }
}

function parseThreadItem(value: Object): ThreadItem | null {
  const outer = asRecord(value);
  const record = outer["item"] !== undefined && outer["item"] !== null ? asRecord(outer["item"]) : outer;
  const id = firstString(record, ["id", "itemId", "messageId"]) || firstString(outer, ["sourceItemId"]);
  const role = firstString(record, ["role", "kind", "type"]).toLowerCase();
  let kind: ThreadItemKind = "unknown";
  if (role === "user" || role === "user-message") {
    kind = "user";
  } else if (role === "assistant" || role === "assistant-message") {
    kind = "assistant";
  } else if (role.includes("tool")) {
    kind = "tool";
  } else if (role.includes("plan")) {
    kind = "plan";
  } else if (role.includes("system")) {
    kind = "system";
  }
  const text = firstString(record, ["text", "markdown", "body", "content", "title", "label"]);
  if (id.length === 0 && text.length === 0) {
    return null;
  }
  return {
    id: id.length > 0 ? id : `item-${text.slice(0, 16)}`,
    kind,
    text,
    createdAt: firstString(record, ["createdAt", "timestamp", "at"]),
    awaitingInput: record["awaitingInput"] === true || record["pending"] === true,
  };
}

export function parseThread(snapshotJson: string, threadId: string): ParsedThread {
  try {
    const root = asRecord(JSON.parse(snapshotJson) as Object);
    const projection = asRecord(root["projection"]);
    let rawItems: Object[] = asArray(projection["timeline"]);
    if (rawItems.length === 0) {
      rawItems = asArray(projection["items"]);
    }
    if (rawItems.length === 0) {
      rawItems = asArray(projection["turnItems"]);
    }
    const items: ThreadItem[] = [];
    for (let i = 0; i < rawItems.length; i++) {
      const parsed = parseThreadItem(rawItems[i]);
      if (parsed !== null) {
        items.push(parsed);
      }
    }
    const threadRecord = asRecord(projection["thread"]);
    const title = firstString(threadRecord, ["title"]) || firstString(root, ["title"]) || "Thread";
    return { id: threadId, title, items };
  } catch {
    return { id: threadId, title: "Thread", items: [] };
  }
}
