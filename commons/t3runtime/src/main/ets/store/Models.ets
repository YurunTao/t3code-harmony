/**
 * Typed view-models for the JSON the facade returns (`ShellSnapshot.snapshotJson`,
 * `ThreadSnapshot.snapshotJson`), plus ArkTS-strict parsers aligned with `@t3tools/contracts`
 * (`OrchestrationV2ShellSnapshot` & `OrchestrationV2ThreadDetailSnapshot`).
 */

export interface ProjectRow {
  readonly id: string;
  readonly title: string;
  readonly workspaceRoot: string;
}

export type ThreadStatus =
  | "idle"
  | "preparing"
  | "queued"
  | "running"
  | "waiting"
  | "settled"
  | "unknown";

export interface ThreadRow {
  readonly id: string;
  readonly title: string;
  readonly projectId: string;
  readonly status: ThreadStatus;
  readonly updatedAt: string;
  readonly pinned: boolean;
  readonly unread: boolean;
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
  /** Timeline items, oldest first. */
  readonly items: ThreadItem[];
}

export type ThreadItemKind = "user" | "assistant" | "tool" | "plan" | "system" | "unknown";

export interface ThreadItem {
  readonly id: string;
  readonly kind: ThreadItemKind;
  /** Markdown body for message items; a label for tool/plan items. */
  readonly text: string;
  readonly createdAt: string;
  /** True when a run is awaiting user approval / input for this item. */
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

function normalizeThreadStatus(raw: string): ThreadStatus {
  const lowered = raw.toLowerCase();
  if (lowered.length === 0 || lowered === "idle" || lowered === "completed" || lowered === "interrupted" || lowered === "failed" || lowered === "ready") {
    return "idle";
  }
  if (lowered === "settled") {
    return "settled";
  }
  if (BUSY_STATUSES.has(lowered)) {
    return lowered as ThreadStatus;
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
  return {
    id,
    title: title.length > 0 ? title : id,
    workspaceRoot: firstString(record, ["workspaceRoot", "root", "path"]),
  };
}

function parseThreadRow(value: Object): ThreadRow | null {
  const record = asRecord(value);
  const id = firstString(record, ["id", "threadId"]);
  if (id.length === 0) {
    return null;
  }
  const settledAt = record["settledAt"];
  let rawStatus = firstString(record, ["latestRunStatus", "status", "state", "phase"]);
  if (rawStatus.length === 0 && typeof settledAt === "string" && settledAt.length > 0) {
    rawStatus = "settled";
  }
  const title = firstString(record, ["title", "name"]);
  const pinnedAt = record["pinnedAt"];
  const pinned = record["pinned"] === true || (typeof pinnedAt === "string" && pinnedAt.length > 0);
  return {
    id,
    title: title.length > 0 ? title : "Untitled",
    projectId: firstString(record, ["projectId", "project"]),
    status: normalizeThreadStatus(rawStatus),
    updatedAt: firstString(record, ["updatedAt", "updated"]),
    pinned,
    unread: record["unread"] === true,
  };
}

/** Parse a `ShellSnapshot.snapshotJson` string into view-models. */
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
  // OrchestrationV2ProjectedTurnItem wraps the item under `outer.item`.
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

/** Parse a `ThreadSnapshot.snapshotJson` string into a timeline view-model. */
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
    if (rawItems.length === 0) {
      rawItems = asArray(root["items"]);
    }
    if (rawItems.length === 0) {
      rawItems = asArray(root["turnItems"]);
    }
    const items: ThreadItem[] = [];
    for (let i = 0; i < rawItems.length; i++) {
      const parsed = parseThreadItem(rawItems[i]);
      if (parsed !== null) {
        items.push(parsed);
      }
    }
    const threadRecord = asRecord(projection["thread"]);
    const title =
      firstString(threadRecord, ["title"]) ||
      firstString(root, ["title"]) ||
      firstString(projection, ["title"]) ||
      "Thread";
    return { id: threadId, title, items };
  } catch {
    return { id: threadId, title: "Thread", items: [] };
  }
}
