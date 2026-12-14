/**
 * Pure TypeScript projectors translating `@t3tools/contracts` wire shapes into compact, ArkTS-safe
 * view-models. Keeping this projection logic in the bundled TypeScript layer gives us full fidelity
 * against real contract fields (runs, messages, visibleTurnItems, runtimeRequests, plans, VCS, PRs,
 * issues, workflows, usage) without guessing field names inside ArkTS.
 */

import { isOrchestrationV2WorkActive } from "@t3tools/contracts";

// ---- Shared plain view-model types (mirrored 1:1 in t3runtime.d.ts) ----

export type ThreadItemKind = "user" | "assistant" | "tool" | "plan" | "system" | "unknown";

export interface ThreadTimelineItem {
  readonly id: string;
  readonly kind: ThreadItemKind;
  readonly title: string;
  readonly text: string;
  readonly createdAt: string;
  readonly streaming: boolean;
  readonly awaitingInput: boolean;
  readonly requestId: string;
  readonly toolStatus: string;
}

export interface PendingRuntimeRequestView {
  readonly requestId: string;
  readonly kind: string;
  readonly title: string;
  readonly detail: string;
}

export interface ThreadView {
  readonly id: string;
  readonly title: string;
  readonly projectId: string;
  readonly branch: string;
  readonly worktreePath: string;
  readonly isRunning: boolean;
  readonly activeRunId: string;
  readonly items: ThreadTimelineItem[];
  readonly pendingRequests: PendingRuntimeRequestView[];
}

export interface ProviderModelView {
  readonly id: string;
  readonly name: string;
}

export interface ProviderInfoView {
  readonly instanceId: string;
  readonly driver: string;
  readonly displayName: string;
  readonly defaultModel: string;
  readonly models: ProviderModelView[];
}

export interface UsageBucketView {
  readonly label: string;
  readonly used: number;
  readonly limit: number;
  readonly unit: string;
}

export interface UsageSummaryView {
  readonly provider: string;
  readonly model: string;
  readonly buckets: UsageBucketView[];
}

export interface ServerOverviewView {
  readonly hostname: string;
  readonly cwd: string;
  readonly providers: ProviderInfoView[];
  readonly usage: UsageSummaryView[];
}

export type DiffFileKind = "added" | "modified" | "deleted" | "renamed";

export interface GitChangedFileView {
  readonly path: string;
  readonly oldPath: string;
  readonly kind: DiffFileKind;
  readonly additions: number;
  readonly deletions: number;
}

export interface GitStatusView {
  readonly branch: string;
  readonly ahead: number;
  readonly behind: number;
  readonly files: GitChangedFileView[];
  readonly clean: boolean;
}

export interface CommitView {
  readonly id: string;
  readonly summary: string;
  readonly author: string;
  readonly timestamp: string;
}

export type DiffLineKind = "context" | "added" | "deleted" | "hunk";

export interface DiffLineView {
  readonly kind: DiffLineKind;
  readonly oldNumber: number;
  readonly newNumber: number;
  readonly text: string;
}

export interface FileDiffView {
  readonly path: string;
  readonly lines: DiffLineView[];
}

export interface FileEntryView {
  readonly path: string;
  readonly name: string;
  readonly isDirectory: boolean;
}

export interface FileContentView {
  readonly path: string;
  readonly content: string;
  readonly truncated: boolean;
}

export interface PreviewSessionView {
  readonly id: string;
  readonly title: string;
  readonly url: string;
  readonly kind: string;
}

export interface PullRequestView {
  readonly id: string;
  readonly number: number;
  readonly title: string;
  readonly state: "open" | "draft" | "merged" | "closed";
  readonly author: string;
  readonly branch: string;
  readonly baseBranch: string;
  readonly checksSummary: string;
  readonly updatedAt: string;
}

export interface IssueView {
  readonly id: string;
  readonly number: number;
  readonly title: string;
  readonly state: "open" | "closed";
  readonly author: string;
  readonly labels: string[];
  readonly updatedAt: string;
}

export interface WorkflowRunView {
  readonly id: string;
  readonly name: string;
  readonly branch: string;
  readonly status: "queued" | "running" | "success" | "failure" | "cancelled";
  readonly startedAt: string;
  readonly durationMs: number;
}

// ---- Helpers ----

type Rec = Record<string, unknown>;

function rec(value: unknown): Rec {
  return value !== null && typeof value === "object" && !Array.isArray(value) ? (value as Rec) : {};
}

function arr(value: unknown): unknown[] {
  return Array.isArray(value) ? value : [];
}

function str(value: unknown, fallback = ""): string {
  return typeof value === "string" ? value : fallback;
}

function num(value: unknown, fallback = 0): number {
  return typeof value === "number" && Number.isFinite(value) ? value : fallback;
}

function isoTime(value: unknown): string {
  if (typeof value === "string") return value;
  if (value !== null && typeof value === "object") {
    const asObj = value as { toString?: () => string; epochMillis?: number };
    if (typeof asObj.epochMillis === "number") {
      return new Date(asObj.epochMillis).toISOString();
    }
    if (typeof asObj.toString === "function") {
      const s = asObj.toString();
      if (s !== "[object Object]") return s;
    }
  }
  return "";
}

// ---- Thread projection ----

export function projectThreadView(projectionRaw: unknown, fallbackThreadId: string): ThreadView {
  const proj = rec(projectionRaw);
  const thread = rec(proj["thread"]);
  const id = str(thread["id"], fallbackThreadId);
  const title = str(thread["title"], "Thread");
  const projectId = str(thread["projectId"]);
  const branch = str(thread["branch"]);
  const worktreePath = str(thread["worktreePath"]);

  let isRunning = false;
  try {
    isRunning = isOrchestrationV2WorkActive(projectionRaw as never);
  } catch {
    isRunning = false;
  }

  let activeRunId = "";
  const runs = arr(proj["runs"]);
  for (let i = runs.length - 1; i >= 0; i--) {
    const r = rec(runs[i]);
    const st = str(r["status"]).toLowerCase();
    if (st === "running" || st === "queued" || st === "waiting" || st === "preparing") {
      isRunning = true;
      activeRunId = str(r["id"]);
      break;
    }
  }

  // Index messages by id for turnItems that reference `messageId`.
  const messagesById = new Map<string, Rec>();
  const rawMessages = arr(proj["messages"]);
  for (const m of rawMessages) {
    const mr = rec(m);
    const mid = str(mr["id"]);
    if (mid.length > 0) messagesById.set(mid, mr);
  }

  // Index plans by id.
  const plansById = new Map<string, Rec>();
  for (const p of arr(proj["plans"])) {
    const pr = rec(p);
    const pid = str(pr["id"]);
    if (pid.length > 0) plansById.set(pid, pr);
  }

  // Collect pending runtime requests (approvals / user input).
  const pendingRequests: PendingRuntimeRequestView[] = [];
  const pendingByNodeId = new Map<string, PendingRuntimeRequestView>();
  for (const reqRaw of arr(proj["runtimeRequests"])) {
    const rr = rec(reqRaw);
    if (str(rr["status"]) !== "pending") continue;
    const requestId = str(rr["id"]);
    if (requestId.length === 0) continue;
    const kind = str(rr["kind"], "approval");
    const detailText =
      str(rr["detail"]) ||
      str(rr["title"]) ||
      str(rec(rr["payload"])["command"]) ||
      str(rec(rr["payload"])["reason"]) ||
      `${kind} approval requested`;
    const view: PendingRuntimeRequestView = {
      requestId,
      kind,
      title: str(rr["title"], kind === "user_input" ? "Input requested" : "Approval needed"),
      detail: detailText,
    };
    pendingRequests.push(view);
    const nodeId = str(rr["nodeId"]);
    if (nodeId.length > 0) pendingByNodeId.set(nodeId, view);
  }

  const items: ThreadTimelineItem[] = [];
  const seenMessageIds = new Set<string>();
  const turnRows = arr(proj["visibleTurnItems"]).length > 0 ? arr(proj["visibleTurnItems"]) : arr(proj["turnItems"]);

  for (const row of turnRows) {
    const outer = rec(row);
    const item = outer["item"] !== undefined && outer["item"] !== null ? rec(outer["item"]) : outer;
    const type = str(item["type"]).toLowerCase();
    const itemId = str(item["id"]) || str(outer["sourceItemId"]);
    const nodeId = str(item["nodeId"]);
    const pendingForNode = nodeId.length > 0 ? pendingByNodeId.get(nodeId) : undefined;

    if (type === "user_message" || type === "assistant_message" || type === "system_message") {
      const mid = str(item["messageId"]);
      const msg = mid.length > 0 ? messagesById.get(mid) : undefined;
      if (mid.length > 0) seenMessageIds.add(mid);
      const role = str(msg?.["role"]) || (type === "user_message" ? "user" : type === "assistant_message" ? "assistant" : "system");
      const text = str(msg?.["text"]) || str(item["text"]);
      if (text.length === 0 && msg?.["streaming"] !== true) continue;
      items.push({
        id: itemId || mid || `msg-${items.length}`,
        kind: role === "user" ? "user" : role === "assistant" ? "assistant" : "system",
        title: role === "user" ? "You" : role === "assistant" ? "Assistant" : "System",
        text,
        createdAt: isoTime(msg?.["createdAt"] ?? item["updatedAt"]),
        streaming: msg?.["streaming"] === true,
        awaitingInput: pendingForNode !== undefined,
        requestId: pendingForNode?.requestId ?? "",
        toolStatus: "",
      });
      continue;
    }

    if (type.includes("tool") || type === "command_execution" || type === "file_change" || type === "mcp_tool_call") {
      const toolTitle =
        str(item["title"]) ||
        str(item["toolName"]) ||
        str(item["name"]) ||
        str(item["command"]) ||
        type;
      const summary =
        str(item["detail"]) ||
        str(item["summary"]) ||
        str(item["command"]) ||
        str(item["output"]) ||
        toolTitle;
      const toolStatus = str(item["status"]);
      items.push({
        id: itemId || `tool-${items.length}`,
        kind: "tool",
        title: toolTitle,
        text: summary,
        createdAt: isoTime(item["updatedAt"] ?? item["startedAt"]),
        streaming: toolStatus === "running" || toolStatus === "in_progress",
        awaitingInput: pendingForNode !== undefined,
        requestId: pendingForNode?.requestId ?? "",
        toolStatus,
      });
      continue;
    }

    if (type.includes("plan")) {
      const planId = str(item["planId"]);
      const plan = planId.length > 0 ? plansById.get(planId) : undefined;
      let planText = str(plan?.["markdown"]) || str(item["markdown"]) || str(item["text"]);
      if (planText.length === 0 && Array.isArray(plan?.["steps"])) {
        planText = (plan["steps"] as unknown[])
          .map((s) => {
            const sr = rec(s);
            const mark = str(sr["status"]) === "completed" ? "[x]" : "[ ]";
            return `- ${mark} ${str(sr["step"] ?? sr["label"] ?? sr["title"])}`;
          })
          .join("\n");
      }
      if (planText.length === 0) continue;
      items.push({
        id: itemId || planId || `plan-${items.length}`,
        kind: "plan",
        title: "Plan",
        text: planText,
        createdAt: isoTime(plan?.["updatedAt"] ?? item["updatedAt"]),
        streaming: false,
        awaitingInput: pendingForNode !== undefined,
        requestId: pendingForNode?.requestId ?? "",
        toolStatus: str(plan?.["status"]),
      });
      continue;
    }

    if (type === "notification") {
      const notifText = str(item["detail"]) || str(item["title"]) || str(item["message"]);
      if (notifText.length === 0) continue;
      items.push({
        id: itemId || `notif-${items.length}`,
        kind: "system",
        title: str(item["title"], "Notice"),
        text: notifText,
        createdAt: isoTime(item["updatedAt"]),
        streaming: false,
        awaitingInput: false,
        requestId: "",
        toolStatus: "",
      });
    }
  }

  // Fallback: if turnItems were absent or missed any messages, append remaining messages in order.
  for (const m of rawMessages) {
    const mr = rec(m);
    const mid = str(mr["id"]);
    if (mid.length > 0 && seenMessageIds.has(mid)) continue;
    const role = str(mr["role"], "assistant");
    const text = str(mr["text"]);
    if (text.length === 0 && mr["streaming"] !== true) continue;
    items.push({
      id: mid || `fallback-msg-${items.length}`,
      kind: role === "user" ? "user" : role === "assistant" ? "assistant" : "system",
      title: role === "user" ? "You" : role === "assistant" ? "Assistant" : "System",
      text,
      createdAt: isoTime(mr["createdAt"]),
      streaming: mr["streaming"] === true,
      awaitingInput: false,
      requestId: "",
      toolStatus: "",
    });
  }

  return {
    id,
    title,
    projectId,
    branch,
    worktreePath,
    isRunning,
    activeRunId,
    items,
    pendingRequests,
  };
}

// ---- Server overview (providers + usage) ----

export function projectServerOverview(configRaw: unknown): ServerOverviewView {
  const cfg = rec(configRaw);
  const providers: ProviderInfoView[] = [];
  const usage: UsageSummaryView[] = [];

  for (const pRaw of arr(cfg["providers"])) {
    const p = rec(pRaw);
    const instanceId = str(p["instanceId"]);
    const driver = str(p["driver"]);
    if (instanceId.length === 0) continue;
    const displayName = str(p["displayName"], driver || instanceId);
    const models: ProviderModelView[] = [];
    for (const mRaw of arr(p["models"])) {
      const m = rec(mRaw);
      const id = str(m["slug"] ?? m["id"] ?? m["model"]);
      if (id.length === 0) continue;
      models.push({ id, name: str(m["name"] ?? m["displayName"], id) });
    }
    const defaultModel = str(p["defaultModel"]) || (models.length > 0 ? models[0].id : "");
    providers.push({ instanceId, driver, displayName, defaultModel, models });
  }

  for (const srcRaw of arr(cfg["usageLimitSources"])) {
    const s = rec(srcRaw);
    const provider = str(s["label"] ?? s["displayName"] ?? s["driver"] ?? s["providerInstanceId"], "Provider");
    const buckets: UsageBucketView[] = [];
    for (const wRaw of arr(s["windows"] ?? s["buckets"])) {
      const w = rec(wRaw);
      const label = str(w["label"] ?? w["name"] ?? w["kind"], "Window");
      const usedPercent = num(w["usedPercent"] ?? w["percentUsed"], -1);
      if (usedPercent >= 0) {
        buckets.push({ label, used: Math.round(usedPercent), limit: 100, unit: "%" });
      } else {
        buckets.push({
          label,
          used: num(w["used"]),
          limit: Math.max(1, num(w["limit"], 100)),
          unit: str(w["unit"], "units"),
        });
      }
    }
    if (buckets.length > 0) {
      usage.push({ provider, model: str(s["planName"] ?? s["accountLabel"]), buckets });
    }
  }

  return {
    hostname: str(cfg["hostname"] ?? rec(cfg["environment"])["label"]),
    cwd: str(cfg["cwd"]),
    providers,
    usage,
  };
}

// ---- Git / Diff / Files ----

export function projectGitStatus(raw: unknown): GitStatusView {
  const r = rec(raw);
  const wt = rec(r["workingTree"]);
  const files: GitChangedFileView[] = [];
  for (const fRaw of arr(wt["files"])) {
    const f = rec(fRaw);
    const path = str(f["path"]);
    if (path.length === 0) continue;
    const rawKind = str(f["changeType"] ?? f["status"] ?? f["kind"]).toLowerCase();
    let kind: DiffFileKind = "modified";
    if (rawKind.includes("add") || rawKind.includes("untrack") || rawKind === "a") kind = "added";
    else if (rawKind.includes("del") || rawKind === "d") kind = "deleted";
    else if (rawKind.includes("ren") || rawKind === "r") kind = "renamed";
    files.push({
      path,
      oldPath: str(f["oldPath"]),
      kind,
      additions: num(f["insertions"] ?? f["additions"]),
      deletions: num(f["deletions"]),
    });
  }
  return {
    branch: str(r["refName"] ?? r["branch"]),
    ahead: num(r["aheadCount"]),
    behind: num(r["behindCount"]),
    files,
    clean: r["hasWorkingTreeChanges"] !== true && files.length === 0,
  };
}

export function projectCommits(raw: unknown): CommitView[] {
  const r = rec(raw);
  const out: CommitView[] = [];
  for (const cRaw of arr(r["commits"])) {
    const c = rec(cRaw);
    const sha = str(c["sha"] ?? c["id"]);
    if (sha.length === 0) continue;
    out.push({
      id: sha.slice(0, 8),
      summary: str(c["subject"] ?? c["summary"], "(no message)"),
      author: str(c["author"]),
      timestamp: str(c["committedAt"] ?? c["timestamp"]),
    });
  }
  return out;
}

export function projectFileEntries(raw: unknown): FileEntryView[] {
  const r = rec(raw);
  const out: FileEntryView[] = [];
  for (const eRaw of arr(r["entries"])) {
    const e = rec(eRaw);
    const p = str(e["path"]);
    if (p.length === 0) continue;
    const slash = p.lastIndexOf("/");
    const name = slash >= 0 ? p.slice(slash + 1) : p;
    out.push({
      path: p,
      name,
      isDirectory: str(e["kind"]) === "directory",
    });
  }
  out.sort((a, b) => {
    if (a.isDirectory !== b.isDirectory) return a.isDirectory ? -1 : 1;
    return a.name.localeCompare(b.name);
  });
  return out;
}

/** Compact LCS line diff producing hunk headers + context/added/deleted rows for native DiffReviewView. */
export function buildLineDiff(path: string, oldContents: string, newContents: string): FileDiffView {
  const oldLines = oldContents.length === 0 ? [] : oldContents.split("\n");
  const newLines = newContents.length === 0 ? [] : newContents.split("\n");

  // Cap large files so mobile diffing stays sub-10ms.
  const MAX_LINES = 600;
  if (oldLines.length + newLines.length > MAX_LINES * 2) {
    const lines: DiffLineView[] = [
      {
        kind: "hunk",
        oldNumber: 0,
        newNumber: 0,
        text: `@@ -1,${oldLines.length} +1,${newLines.length} @@ (large file preview)`,
      },
    ];
    for (let i = 0; i < Math.min(newLines.length, 120); i++) {
      lines.push({ kind: "context", oldNumber: i + 1, newNumber: i + 1, text: newLines[i] });
    }
    return { path, lines };
  }

  const m = oldLines.length;
  const n = newLines.length;
  const dp = new Int32Array((m + 1) * (n + 1));
  const stride = n + 1;
  for (let i = m - 1; i >= 0; i--) {
    for (let j = n - 1; j >= 0; j--) {
      if (oldLines[i] === newLines[j]) {
        dp[i * stride + j] = dp[(i + 1) * stride + (j + 1)] + 1;
      } else {
        const down = dp[(i + 1) * stride + j];
        const right = dp[i * stride + (j + 1)];
        dp[i * stride + j] = down >= right ? down : right;
      }
    }
  }

  const raw: DiffLineView[] = [];
  let i = 0;
  let j = 0;
  while (i < m && j < n) {
    if (oldLines[i] === newLines[j]) {
      raw.push({ kind: "context", oldNumber: i + 1, newNumber: j + 1, text: oldLines[i] });
      i++;
      j++;
    } else if (dp[(i + 1) * stride + j] >= dp[i * stride + (j + 1)]) {
      raw.push({ kind: "deleted", oldNumber: i + 1, newNumber: 0, text: oldLines[i] });
      i++;
    } else {
      raw.push({ kind: "added", oldNumber: 0, newNumber: j + 1, text: newLines[j] });
      j++;
    }
  }
  while (i < m) {
    raw.push({ kind: "deleted", oldNumber: i + 1, newNumber: 0, text: oldLines[i] });
    i++;
  }
  while (j < n) {
    raw.push({ kind: "added", oldNumber: 0, newNumber: j + 1, text: newLines[j] });
    j++;
  }

  // Collapse long unchanged regions into standard 3-line context hunks.
  const CONTEXT = 3;
  const changedIndices: number[] = [];
  for (let idx = 0; idx < raw.length; idx++) {
    if (raw[idx].kind !== "context") changedIndices.push(idx);
  }
  if (changedIndices.length === 0) {
    return { path, lines: raw.slice(0, 80) };
  }

  const lines: DiffLineView[] = [];
  let rangeStart = Math.max(0, changedIndices[0] - CONTEXT);
  let rangeEnd = Math.min(raw.length - 1, changedIndices[0] + CONTEXT);
  const emitHunk = (start: number, end: number): void => {
    const first = raw[start];
    const oldStart = first.oldNumber || 1;
    const newStart = first.newNumber || 1;
    lines.push({
      kind: "hunk",
      oldNumber: 0,
      newNumber: 0,
      text: `@@ -${oldStart} +${newStart} @@`,
    });
    for (let k = start; k <= end; k++) lines.push(raw[k]);
  };

  for (let c = 1; c < changedIndices.length; c++) {
    const nextStart = Math.max(0, changedIndices[c] - CONTEXT);
    const nextEnd = Math.min(raw.length - 1, changedIndices[c] + CONTEXT);
    if (nextStart <= rangeEnd + 1) {
      rangeEnd = nextEnd;
    } else {
      emitHunk(rangeStart, rangeEnd);
      rangeStart = nextStart;
      rangeEnd = nextEnd;
    }
  }
  emitHunk(rangeStart, rangeEnd);
  return { path, lines };
}

// ---- Forge (PRs / Issues / Workflows) ----

export function projectPullRequests(raw: unknown): PullRequestView[] {
  const r = rec(raw);
  const list = arr(r["items"] ?? r["pullRequests"]);
  const out: PullRequestView[] = [];
  for (const pRaw of list) {
    const p = rec(pRaw);
    const number = num(p["number"]);
    const id = str(p["id"]) || `${str(p["repository"])}#${number}`;
    if (id.length === 0) continue;
    const rawState = str(p["state"]).toLowerCase();
    let state: "open" | "draft" | "merged" | "closed" = "open";
    if (p["draft"] === true || rawState === "draft") state = "draft";
    else if (rawState === "merged") state = "merged";
    else if (rawState === "closed") state = "closed";
    const checks = rec(p["checksSummary"] ?? p["checks"]);
    const checksSummary =
      typeof p["checksSummary"] === "string"
        ? p["checksSummary"]
        : str(checks["state"] ?? checks["conclusion"] ?? p["reviewDecision"]);
    out.push({
      id,
      number,
      title: str(p["title"], `#${number}`),
      state,
      author: str(rec(p["author"])["login"] ?? rec(p["author"])["name"] ?? p["author"]),
      branch: str(p["headBranch"] ?? p["headRefName"] ?? p["branch"]),
      baseBranch: str(p["baseBranch"] ?? p["baseRefName"]),
      checksSummary,
      updatedAt: str(p["updatedAt"]),
    });
  }
  return out;
}

export function projectIssues(raw: unknown): IssueView[] {
  const r = rec(raw);
  const list = arr(r["items"] ?? r["issues"]);
  const out: IssueView[] = [];
  for (const iRaw of list) {
    const item = rec(iRaw);
    const number = num(item["number"]);
    const id = str(item["id"] ?? item["key"] ?? item["issueKey"]) || `#${number}`;
    if (id.length === 0) continue;
    const labels: string[] = [];
    for (const l of arr(item["labels"])) {
      if (typeof l === "string") labels.push(l);
      else {
        const name = str(rec(l)["name"]);
        if (name.length > 0) labels.push(name);
      }
    }
    out.push({
      id,
      number,
      title: str(item["title"], id),
      state: str(item["state"]).toLowerCase() === "closed" ? "closed" : "open",
      author: str(rec(item["author"])["login"] ?? rec(item["author"])["name"] ?? item["author"]),
      labels,
      updatedAt: str(item["updatedAt"]),
    });
  }
  return out;
}

export function projectWorkflows(raw: unknown): WorkflowRunView[] {
  const r = rec(raw);
  const list = arr(r["runs"] ?? r["items"]);
  const out: WorkflowRunView[] = [];
  for (const wRaw of list) {
    const w = rec(wRaw);
    const id = str(w["id"] ?? w["runId"]);
    if (id.length === 0) continue;
    const st = str(w["status"]).toLowerCase();
    let status: "queued" | "running" | "success" | "failure" | "cancelled" = "queued";
    if (st === "running" || st === "in_progress" || st === "waiting") status = "running";
    else if (st === "completed" || st === "success" || st === "succeeded") status = "success";
    else if (st === "failed" || st === "failure" || st === "error") status = "failure";
    else if (st === "cancelled" || st === "canceled") status = "cancelled";
    out.push({
      id,
      name: str(w["title"] ?? w["name"] ?? w["workflowName"], id),
      branch: str(w["branch"] ?? w["workflowId"]),
      status,
      startedAt: str(w["startedAt"] ?? w["createdAt"]),
      durationMs: num(w["durationMs"]),
    });
  }
  return out;
}

export function projectPreviews(raw: unknown): PreviewSessionView[] {
  const r = rec(raw);
  const out: PreviewSessionView[] = [];
  for (const sRaw of arr(r["sessions"])) {
    const s = rec(sRaw);
    const id = str(s["id"] ?? s["tabId"]);
    const url = str(s["url"]);
    if (id.length === 0 && url.length === 0) continue;
    out.push({
      id: id || url,
      title: str(s["title"], url || "Preview"),
      url,
      kind: url.includes("localhost") || url.includes("127.0.0.1") ? "localhost" : "html",
    });
  }
  return out;
}
