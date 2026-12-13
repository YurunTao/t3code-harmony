/**
 * Typed view-models for the JSON the facade returns (`ShellSnapshot.snapshotJson`,
 * `ThreadSnapshot.snapshotJson`), plus defensive parsers.
 *
 * The upstream wire shapes (`OrchestrationV2ShellSnapshot`, thread snapshots) are large schemas; these
 * parsers pull out only what the UI needs and tolerate field-name variation. Exact field names are a
 * Gate 0 verification item — if a list renders empty on device, the parser keys below are the first
 * place to adjust.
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

const BUSY_STATUSES: ReadonlySet<string> = new Set([
  "preparing",
  "queued",
  "running",
  "waiting",
]);

function asRecord(value: unknown): Record<string, unknown> {
  return value !== null && typeof value === "object" ? (value as Record<string, unknown>) : {};
}

function firstString(record: Record<string, unknown>, keys: string[]): string {
  for (const key of keys) {
    const value = record[key];
    if (typeof value === "string" && value.length > 0) {
      return value;
    }
  }
  return "";
}

function normalizeThreadStatus(raw: string): ThreadStatus {
  const lowered = raw.toLowerCase();
  if (lowered === "idle" || lowered === "settled") {
    return lowered as ThreadStatus;
  }
  if (BUSY_STATUSES.has(lowered)) {
    return lowered as ThreadStatus;
  }
  return "unknown";
}

function parseProject(value: unknown): ProjectRow | null {
  const record = asRecord(value);
  const id = firstString(record, ["id", "projectId", "projectId "]);
  if (id.length === 0) {
    return null;
  }
  return {
    id,
    title: firstString(record, ["title", "name", "label"]) || id,
    workspaceRoot: firstString(record, ["workspaceRoot", "root", "path"]),
  };
}

function parseThread(value: unknown): ThreadRow | null {
  const record = asRecord(value);
  const id = firstString(record, ["id", "threadId"]);
  if (id.length === 0) {
    return null;
  }
  const rawStatus = firstString(record, ["status", "state", "phase"]);
  return {
    id,
    title: firstString(record, ["title", "name"]) || "Untitled",
    projectId: firstString(record, ["projectId", "project"]),
    status: normalizeThreadStatus(rawStatus),
    updatedAt: firstString(record, ["updatedAt", "updated"]),
    pinned: record["pinned"] === true,
    unread: record["unread"] === true,
  };
}

/** Parse a `ShellSnapshot.snapshotJson` string into view-models. */
export function parseShell(snapshotJson: string | null, status: string, generation: number): ParsedShell {
  if (snapshotJson === null || snapshotJson.length === 0) {
    return { status, generation, projects: [], threads: [], error: null };
  }
  try {
    const root = asRecord(JSON.parse(snapshotJson));
    const projectsRaw = Array.isArray(root["projects"]) ? (root["projects"] as unknown[]) : [];
    const threadsRaw = Array.isArray(root["threads"]) ? (root["threads"] as unknown[]) : [];
    const projects: ProjectRow[] = [];
    for (const item of projectsRaw) {
      const parsed = parseProject(item);
      if (parsed !== null) {
        projects.push(parsed);
      }
    }
    const threads: ThreadRow[] = [];
    for (const item of threadsRaw) {
      const parsed = parseThread(item);
      if (parsed !== null) {
        threads.push(parsed);
      }
    }
    return { status, generation, projects, threads, error: null };
  } catch {
    return { status, generation, projects: [], threads: [], error: "Could not parse shell snapshot." };
  }
}

function parseThreadItem(value: unknown): ThreadItem | null {
  const record = asRecord(value);
  const id = firstString(record, ["id", "itemId", "messageId"]);
  const role = firstString(record, ["role", "kind", "type"]).toLowerCase();
  let kind: ThreadItemKind = "unknown";
  if (role === "user") {
    kind = "user";
  } else if (role === "assistant") {
    kind = "assistant";
  } else if (role.includes("tool")) {
    kind = "tool";
  } else if (role.includes("plan")) {
    kind = "plan";
  } else if (role.includes("system")) {
    kind = "system";
  }
  const text = firstString(record, ["text", "body", "content", "title", "label"]);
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
    const root = asRecord(JSON.parse(snapshotJson));
    // Timeline items may live under `items`, `turnItems`, or nested in a projection.
    let rawItems: unknown[] = [];
    if (Array.isArray(root["items"])) {
      rawItems = root["items"] as unknown[];
    } else if (Array.isArray(root["turnItems"])) {
      rawItems = root["turnItems"] as unknown[];
    } else {
      const projection = asRecord(root["projection"]);
      if (Array.isArray(projection["items"])) {
        rawItems = projection["items"] as unknown[];
      } else if (Array.isArray(projection["turnItems"])) {
        rawItems = projection["turnItems"] as unknown[];
      }
    }
    const items: ThreadItem[] = [];
    for (const raw of rawItems) {
      const parsed = parseThreadItem(raw);
      if (parsed !== null) {
        items.push(parsed);
      }
    }
    const title = firstString(root, ["title"]) || firstString(asRecord(root["projection"]), ["title"]) || "Thread";
    return { id: threadId, title, items };
  } catch {
    return { id: threadId, title: "Thread", items: [] };
  }
}
