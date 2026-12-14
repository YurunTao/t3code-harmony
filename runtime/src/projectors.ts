/**
 * Pure TypeScript projectors translating `@t3tools/contracts` wire shapes into rich, ArkTS-safe
 * view-models matching the official T3 Code mobile client (`apps/mobile-nitro`).
 *
 * Key upgrades over v3:
 *  - Collapsible Thinking / Reasoning blocks (`kind: "thinking"`)
 *  - Grouped Tool Activity strips (`kind: "tool_group"` with expandable `ToolCallDetailView[]`)
 *  - Proposed Plan cards with `planId` for 1-tap "Approve & Implement"
 *  - Full `PendingRuntimeRequestView` supporting both Approval options AND structured User Input questions
 *  - Thread model/effort/runtimeMode/interactionMode/activeToolLabel metadata for the official Composer
 *  - Unified patch parser (`parseUnifiedDiff`) for `getFullThreadDiff` multi-repo diffs
 */

import { isOrchestrationV2WorkActive } from "@t3tools/contracts";
import { projectMonogram } from "./ohosThemes.ts";

// ---- Shared plain view-model types (mirrored 1:1 in t3runtime.d.ts) ----

export type ThreadStatusView =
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

export interface ProjectSummaryView {
  readonly id: string;
  readonly title: string;
  readonly workspaceRoot: string;
  readonly monogramInitial: string;
  readonly monogramBg: string;
  readonly monogramFg: string;
}

export interface ThreadSummaryView {
  readonly id: string;
  readonly title: string;
  readonly projectId: string;
  readonly branch: string;
  readonly worktreePath: string;
  readonly status: ThreadStatusView;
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

export interface ShellView {
  readonly environmentId: string;
  readonly status: string;
  readonly generation: number;
  readonly projects: ProjectSummaryView[];
  readonly threads: ThreadSummaryView[];
  readonly error: string | null;
}

export type ThreadItemKind =
  | "user"
  | "assistant"
  | "thinking"
  | "tool_group"
  | "tool"
  | "plan"
  | "question_answer"
  | "divider"
  | "system"
  | "unknown";

export type ToolCategoryIcon =
  | "command"
  | "read"
  | "edit"
  | "search"
  | "browser"
  | "agent"
  | "thinking"
  | "tool";

export interface MessageAttachmentView {
  readonly id: string;
  readonly name: string;
  readonly mimeType: string;
  readonly isImage: boolean;
  readonly sizeBytes: number;
  readonly dataUrl: string;
}

export interface ToolCallDetailView {
  readonly id: string;
  readonly icon: ToolCategoryIcon;
  readonly title: string;
  readonly subtitle: string;
  readonly status: "running" | "success" | "failure" | "neutral";
  readonly command: string;
  readonly output: string;
  readonly filePath: string;
}

export interface ThreadTimelineItem {
  readonly id: string;
  readonly kind: ThreadItemKind;
  readonly title: string;
  readonly subtitle: string;
  readonly text: string;
  readonly createdAt: string;
  readonly displayTime: string;
  readonly streaming: boolean;
  readonly awaitingInput: boolean;
  readonly requestId: string;
  readonly toolStatus: string;
  readonly icon: ToolCategoryIcon;
  readonly planId: string;
  readonly toolCalls: ToolCallDetailView[];
  readonly attachments: string[];
  readonly attachmentItems: MessageAttachmentView[];
}

export interface PendingApprovalOptionView {
  readonly decision: string;
  readonly label: string;
}

export interface PendingQuestionOptionView {
  readonly label: string;
  readonly description: string;
  readonly value: string;
  readonly preview: string;
}

export interface PendingUserQuestionView {
  readonly id: string;
  readonly header: string;
  readonly question: string;
  readonly multiSelect: boolean;
  readonly minSelections: number;
  readonly allowCustomAnswer: boolean;
  readonly initialAnswer: string;
  readonly required: boolean;
  readonly options: PendingQuestionOptionView[];
}

export interface PendingRuntimeRequestView {
  readonly requestId: string;
  readonly kind: string;
  readonly title: string;
  readonly detail: string;
  readonly reason: string;
  readonly canRespond: boolean;
  readonly dismissible: boolean;
  readonly responseCapability: string;
  readonly options: PendingApprovalOptionView[];
  readonly questions: PendingUserQuestionView[];
}

export interface QueuedRunView {
  readonly runId: string;
  readonly messageId: string;
  readonly text: string;
  readonly attachmentCount: number;
  readonly queuePosition: number;
  readonly createdAt: string;
  readonly startsOwnTurn: boolean;
}

export interface ThreadView {
  readonly id: string;
  readonly title: string;
  readonly projectId: string;
  readonly branch: string;
  readonly worktreePath: string;
  readonly isRunning: boolean;
  readonly activeRunId: string;
  readonly activeToolLabel: string;
  readonly modelProvider: string;
  readonly modelProviderInstanceId: string;
  readonly modelId: string;
  readonly modelDisplayName: string;
  readonly effort: string;
  readonly runtimeMode: string;
  readonly interactionMode: string;
  readonly items: ThreadTimelineItem[];
  readonly pendingRequests: PendingRuntimeRequestView[];
  readonly queuedRuns: QueuedRunView[];
  readonly queueHeld: boolean;
  readonly canSendQueuedNow: boolean;
  readonly canPromoteQueuedToSteer: boolean;
}

export interface EffortChoiceView {
  readonly id: string;
  readonly label: string;
}

export interface ProviderModelView {
  readonly id: string;
  readonly name: string;
  readonly effortOptionId: string;
  readonly effortOptions: string[];
  readonly effortChoices: EffortChoiceView[];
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
  readonly resetsAt: string;
}

export interface UsageSummaryView {
  readonly provider: string;
  readonly model: string;
  readonly buckets: UsageBucketView[];
}

export interface UsageProviderBreakdownView {
  readonly provider: string;
  readonly costUsd: number;
  readonly totalTokens: number;
  readonly sessions: number;
}

export interface UsageModelBreakdownView {
  readonly provider: string;
  readonly model: string;
  readonly costUsd: number;
  readonly totalTokens: number;
  readonly inputTokens: number;
  readonly outputTokens: number;
  readonly cacheReadTokens: number;
}

export interface UsageAnalyticsView {
  readonly days: number;
  readonly totalCostUsd: number;
  readonly totalTokens: number;
  readonly inputTokens: number;
  readonly outputTokens: number;
  readonly cacheReadTokens: number;
  readonly sessions: number;
  readonly providers: UsageProviderBreakdownView[];
  readonly models: UsageModelBreakdownView[];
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

export interface ThreadDiffBundleView {
  readonly files: GitChangedFileView[];
  readonly diffs: FileDiffView[];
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
  readonly url: string;
  readonly repository: string;
}

export interface IssueView {
  readonly id: string;
  readonly number: number;
  readonly title: string;
  readonly state: "open" | "closed";
  readonly author: string;
  readonly labels: string[];
  readonly updatedAt: string;
  readonly url: string;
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
    const asObj = value as { toJSON?: () => unknown; toString?: () => string; epochMillis?: number };
    if (typeof asObj.epochMillis === "number") {
      return new Date(asObj.epochMillis).toISOString();
    }
    if (typeof asObj.toJSON === "function") {
      const jsonVal = asObj.toJSON();
      if (typeof jsonVal === "string") return jsonVal;
    }
    if (typeof asObj.toString === "function") {
      const s = asObj.toString();
      if (s !== "[object Object]") return s;
    }
  }
  return "";
}

function pad2(n: number): string {
  return n < 10 ? `0${n}` : `${n}`;
}

export function formatShortTimestamp(iso: string): string {
  if (iso.length === 0) return "";
  const ms = Date.parse(iso);
  if (!Number.isFinite(ms)) return "";
  const d = new Date(ms);
  const now = new Date();
  const sameDay =
    d.getFullYear() === now.getFullYear() &&
    d.getMonth() === now.getMonth() &&
    d.getDate() === now.getDate();
  const hm = `${pad2(d.getHours())}:${pad2(d.getMinutes())}`;
  if (sameDay) return hm;
  return `${d.getMonth() + 1}/${d.getDate()} ${hm}`;
}

function baseName(filePath: string): string {
  if (filePath.length === 0) return "";
  const normalized = filePath.replace(/\\/g, "/");
  const idx = normalized.lastIndexOf("/");
  return idx >= 0 ? normalized.slice(idx + 1) : normalized;
}

function compactText(text: string, maxLen: number): string {
  const oneLine = text.replace(/\s+/g, " ").trim();
  if (oneLine.length <= maxLen) return oneLine;
  return `${oneLine.slice(0, maxLen - 1)}…`;
}

function classifyTool(type: string, name: string, command: string, filePath: string): ToolCategoryIcon {
  const lowType = type.toLowerCase();
  const lowName = name.toLowerCase();
  if (lowType === "command_execution" || lowName.includes("bash") || lowName.includes("shell") || lowName.includes("command") || lowName.includes("terminal") || command.length > 0) {
    return "command";
  }
  if (lowType === "file_change" || lowName.includes("edit") || lowName.includes("write") || lowName.includes("patch") || lowName.includes("replace") || lowName.includes("multi_edit")) {
    return "edit";
  }
  if (lowName.includes("read") || lowName.includes("view") || lowName.includes("cat") || lowName.includes("outline")) {
    return "read";
  }
  if (lowName.includes("grep") || lowName.includes("search") || lowName.includes("find") || lowName.includes("glob") || lowName.includes("list")) {
    return "search";
  }
  if (lowName.includes("browser") || lowName.includes("web") || lowName.includes("preview") || lowName.includes("fetch") || lowName.includes("url")) {
    return "browser";
  }
  if (lowType.includes("subagent") || lowName.includes("agent") || lowName.includes("delegate") || lowName.includes("swarm")) {
    return "agent";
  }
  if (filePath.length > 0) return "read";
  return "tool";
}

function normalizeToolStatus(raw: string): "running" | "success" | "failure" | "neutral" {
  const s = raw.toLowerCase();
  if (s === "running" || s === "in_progress" || s === "pending" || s === "started" || s === "queued") {
    return "running";
  }
  if (s === "failed" || s === "error" || s === "declined" || s === "cancelled" || s === "canceled") {
    return "failure";
  }
  if (s === "completed" || s === "success" || s === "succeeded" || s === "done" || s === "ok") {
    return "success";
  }
  return "neutral";
}

function buildToolCallDetail(item: Rec, itemId: string, fallbackIdx: number): ToolCallDetailView {
  const type = str(item["type"]).toLowerCase();
  const args = rec(item["args"] ?? item["input"] ?? item["arguments"] ?? item["payload"]);
  const rawName = str(item["toolName"]) || str(item["name"]) || str(item["title"]) || type;
  const command =
    str(item["command"]) ||
    str(args["command"]) ||
    str(args["CommandLine"]) ||
    str(args["cmd"]);
  const filePath =
    str(item["filePath"]) ||
    str(item["path"]) ||
    str(args["filePath"]) ||
    str(args["path"]) ||
    str(args["Path"]) ||
    str(args["file_path"]) ||
    str(args["TargetFile"]);
  const changedPaths = arr(item["changedFiles"] ?? item["paths"])
    .map((p) => (typeof p === "string" ? p : str(rec(p)["path"])))
    .filter((p) => p.length > 0);
  const effectivePath = filePath || (changedPaths.length > 0 ? changedPaths[0] : "");
  const icon = classifyTool(type, rawName, command, effectivePath);
  const status = normalizeToolStatus(str(item["status"]));

  let title = str(item["title"]);
  if (title.length === 0) {
    if (icon === "command" && command.length > 0) {
      title = `Run ${compactText(command, 48)}`;
    } else if (icon === "edit" && effectivePath.length > 0) {
      title = `Edit ${baseName(effectivePath)}`;
    } else if (icon === "read" && effectivePath.length > 0) {
      title = `Read ${baseName(effectivePath)}`;
    } else if (icon === "search") {
      const q = str(args["query"] ?? args["pattern"] ?? args["Query"] ?? item["query"]);
      title = q.length > 0 ? `Search "${compactText(q, 36)}"` : rawName || "Search";
    } else {
      title = rawName || "Tool call";
    }
  } else {
    title = compactText(title, 64);
  }

  const subtitle =
    effectivePath.length > 0
      ? effectivePath
      : command.length > 0
        ? compactText(command, 80)
        : str(item["detail"]) || str(item["summary"]);

  let output =
    str(item["output"]) ||
    str(item["result"]) ||
    str(item["diffStr"]) ||
    str(item["detail"]) ||
    str(item["summary"]);
  if (output.length > 4000) {
    output = `${output.slice(0, 4000)}\n… (truncated)`;
  }

  return {
    id: itemId || `tool-${fallbackIdx}`,
    icon,
    title,
    subtitle: compactText(subtitle, 100),
    status,
    command,
    output,
    filePath: effectivePath,
  };
}

function summarizeToolGroup(calls: ToolCallDetailView[]): {
  title: string;
  subtitle: string;
  icon: ToolCategoryIcon;
  status: string;
  running: boolean;
} {
  let runningCall: ToolCallDetailView | undefined;
  let failedCount = 0;
  let reads = 0;
  let edits = 0;
  let cmds = 0;
  let searches = 0;
  let browsers = 0;
  let agents = 0;
  let thoughts = 0;
  for (const c of calls) {
    if (c.status === "running") runningCall = c;
    if (c.status === "failure") failedCount++;
    if (c.icon === "read") reads++;
    else if (c.icon === "edit") edits++;
    else if (c.icon === "command") cmds++;
    else if (c.icon === "search") searches++;
    else if (c.icon === "browser") browsers++;
    else if (c.icon === "agent") agents++;
    else if (c.icon === "thinking") thoughts++;
  }

  const toolCount = calls.length - thoughts;

  if (calls.length === 1) {
    const only = calls[0];
    return {
      title: only.title,
      subtitle: only.subtitle,
      icon: only.icon,
      status: only.status,
      running: only.status === "running",
    };
  }

  // Only thinking steps in this run segment.
  if (toolCount === 0) {
    const last = calls[calls.length - 1];
    return {
      title: runningCall !== undefined ? "Thinking…" : `Thought (${thoughts})`,
      subtitle: last.subtitle,
      icon: "thinking",
      status: runningCall !== undefined ? "running" : "success",
      running: runningCall !== undefined,
    };
  }

  const parts: string[] = [];
  if (reads > 0) parts.push(`${reads} ${reads === 1 ? "read" : "reads"}`);
  if (edits > 0) parts.push(`${edits} ${edits === 1 ? "edit" : "edits"}`);
  if (cmds > 0) parts.push(`${cmds} ${cmds === 1 ? "cmd" : "cmds"}`);
  if (searches > 0) parts.push(`${searches} ${searches === 1 ? "search" : "searches"}`);
  if (browsers > 0) parts.push(`${browsers} browser`);
  if (agents > 0) parts.push(`${agents} ${agents === 1 ? "agent" : "agents"}`);
  const other = toolCount - (reads + edits + cmds + searches + browsers + agents);
  if (other > 0) parts.push(`${other} ${other === 1 ? "tool" : "tools"}`);

  let title = `${toolCount} ${toolCount === 1 ? "tool" : "tools"}`;
  let icon: ToolCategoryIcon = "tool";
  if (toolCount === 1) {
    const onlyTool = calls.find((c) => c.icon !== "thinking") ?? calls[0];
    title = onlyTool.title;
    icon = onlyTool.icon;
  } else if (reads === toolCount) {
    title = `Read ${reads} files`;
    icon = "read";
  } else if (edits === toolCount) {
    title = `Edited ${edits} files`;
    icon = "edit";
  } else if (cmds === toolCount) {
    title = `Ran ${cmds} commands`;
    icon = "command";
  } else if (searches === toolCount) {
    title = `Ran ${searches} searches`;
    icon = "search";
  } else if (browsers === toolCount) {
    title = `Browser · ${browsers} actions`;
    icon = "browser";
  } else if (agents === toolCount) {
    title = `${agents} subagents`;
    icon = "agent";
  } else if (edits > 0) {
    icon = "edit";
  } else if (cmds > 0) {
    icon = "command";
  } else if (reads > 0) {
    icon = "read";
  }

  const subtitle = runningCall !== undefined ? runningCall.title : parts.join(" · ");
  const status = runningCall !== undefined ? "running" : failedCount > 0 ? "failure" : "success";
  return { title, subtitle, icon, status, running: runningCall !== undefined };
}

const IMAGE_EXT_RE = /\.(png|jpe?g|webp|gif|bmp|avif|heic|svg)(?:[?#]|$)/i;

function extractAttachmentViews(rawList: unknown): {
  names: string[];
  items: MessageAttachmentView[];
} {
  const names: string[] = [];
  const items: MessageAttachmentView[] = [];
  for (const aRaw of arr(rawList)) {
    const a = rec(aRaw);
    const id = str(a["id"] ?? a["attachmentId"]);
    const name = str(a["name"] ?? a["filename"] ?? a["path"], id || "Attachment");
    const mimeType = str(a["mimeType"] ?? a["contentType"]);
    const type = str(a["type"]).toLowerCase();
    const dataUrl = str(a["dataUrl"] ?? a["url"] ?? a["previewUrl"]);
    const isImage =
      type === "image" ||
      mimeType.toLowerCase().startsWith("image/") ||
      dataUrl.startsWith("data:image/") ||
      IMAGE_EXT_RE.test(name);
    if (name.length > 0) {
      names.push(name);
    }
    if (id.length > 0 || dataUrl.length > 0 || name.length > 0) {
      items.push({
        id,
        name,
        mimeType,
        isImage,
        sizeBytes: num(a["sizeBytes"] ?? a["size"]),
        dataUrl,
      });
    }
  }
  return { names, items };
}

function extractPlanTitle(markdown: string, fallback: string): string {
  const lines = markdown.split("\n");
  for (const line of lines) {
    const trimmed = line.trim();
    if (trimmed.startsWith("#")) {
      const heading = trimmed.replace(/^#+\s*/, "").trim();
      if (heading.length > 0) return heading;
    }
  }
  return fallback;
}

function extractShortModelName(modelId: string): string {
  if (modelId.length === 0) return "";
  const slash = modelId.lastIndexOf("/");
  const clean = slash >= 0 ? modelId.slice(slash + 1) : modelId;
  return clean.replace(/^claude-/, "Claude ").replace(/^gpt-/, "GPT-").replace(/^gemini-/, "Gemini ");
}

const REASONING_OPTION_IDS = new Set([
  "effort",
  "reasoningEffort",
  "reasoning_effort",
  "thought_level",
  "thinkingLevel",
  "thinking_level",
  "variant",
]);

function extractEffortFromSelection(modelSel: Rec): string {
  const rawOpts = modelSel["options"];
  if (Array.isArray(rawOpts)) {
    for (const entryRaw of rawOpts) {
      const entry = rec(entryRaw);
      const oid = str(entry["id"]);
      if (REASONING_OPTION_IDS.has(oid) && typeof entry["value"] === "string" && entry["value"].length > 0) {
        return entry["value"];
      }
    }
  } else {
    const obj = rec(rawOpts);
    for (const key of REASONING_OPTION_IDS) {
      const val = str(obj[key]);
      if (val.length > 0) return val;
    }
  }
  return str(modelSel["effort"]);
}

function isSyntheticBackgroundNotice(item: Rec, msg: Rec | undefined, text: string): boolean {
  const trimmed = text.trim();
  if (trimmed === "Background task completed." || trimmed.startsWith("<SYSTEM_MESSAGE>")) {
    return true;
  }
  const createdBy = str(item["createdBy"] ?? msg?.["createdBy"]);
  const creationSource = str(item["creationSource"] ?? msg?.["creationSource"]);
  if (createdBy === "agent" && creationSource === "server" && trimmed.toLowerCase().startsWith("background task")) {
    return true;
  }
  return false;
}

function formatEffortFallbackLabel(id: string): string {
  const low = id.toLowerCase();
  if (low === "xhigh") return "Extra High";
  if (low === "none") return "Off";
  if (low.length === 0) return "";
  return low[0].toUpperCase() + low.slice(1);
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

  const modelSel = rec(thread["modelSelection"]);
  const modelProvider = str(modelSel["provider"]);
  const modelProviderInstanceId = str(modelSel["instanceId"] ?? modelSel["providerInstanceId"]);
  const modelId = str(modelSel["model"]);
  const effort = extractEffortFromSelection(modelSel);
  const runtimeMode = str(thread["runtimeMode"], "full-access");
  const interactionMode = str(thread["interactionMode"], "default");

  let isRunning = false;
  try {
    isRunning = isOrchestrationV2WorkActive(projectionRaw as never);
  } catch {
    isRunning = false;
  }

  let activeRunId = "";
  let activeRunStatus = "";
  const runs = arr(proj["runs"]);
  for (let i = runs.length - 1; i >= 0; i--) {
    const r = rec(runs[i]);
    const st = str(r["status"]).toLowerCase();
    if (st === "running" || st === "starting" || st === "preparing" || st === "waiting" || st === "interrupting") {
      isRunning = true;
      activeRunId = str(r["id"]);
      activeRunStatus = st;
      break;
    }
  }

  // Index messages by id for turnItems and queued runs that reference `messageId`.
  const messagesById = new Map<string, Rec>();
  const rawMessages = arr(proj["messages"]);
  for (const m of rawMessages) {
    const mr = rec(m);
    const mid = str(mr["id"]);
    if (mid.length > 0) messagesById.set(mid, mr);
  }

  // Derive user-queued runs matching upstream `deriveThreadQueueWorkflowState`:
  // status === "queued", excluding automatic delegatedCompletion/notification triggers.
  const queuedRunMessageIds = new Set<string>();
  const queuedCandidates: Array<{ run: Rec; sortPos: number; sortOrd: number }> = [];
  let queueHeld = false;
  for (let i = 0; i < runs.length; i++) {
    const r = rec(runs[i]);
    if (str(r["status"]).toLowerCase() !== "queued") continue;
    if (r["queueHeld"] === true) queueHeld = true;
    const msgId = str(r["userMessageId"]);
    const linkedMsg = msgId.length > 0 ? messagesById.get(msgId) : undefined;
    if (linkedMsg !== undefined) {
      if (linkedMsg["delegatedCompletion"] !== undefined || linkedMsg["notification"] !== undefined) {
        continue;
      }
      const txt = str(linkedMsg["text"]);
      if (isSyntheticBackgroundNotice(r, linkedMsg, txt)) {
        continue;
      }
    }
    const ord = num(r["ordinal"], i);
    const pos = typeof r["queuePosition"] === "number" ? (r["queuePosition"] as number) : ord;
    queuedCandidates.push({ run: r, sortPos: pos, sortOrd: ord });
    if (msgId.length > 0) queuedRunMessageIds.add(msgId);
  }
  queuedCandidates.sort((a, b) => a.sortPos - b.sortPos || a.sortOrd - b.sortOrd);
  const queuedRuns: QueuedRunView[] = queuedCandidates.map(({ run, sortPos }) => {
    const runId = str(run["id"]);
    const messageId = str(run["userMessageId"]);
    const linkedMsg = messageId.length > 0 ? messagesById.get(messageId) : undefined;
    const msgCtx = linkedMsg !== undefined ? rec(linkedMsg["context"]) : {};
    const guestCtx = rec(msgCtx["guest"]);
    const text =
      str(guestCtx["text"]) ||
      (linkedMsg !== undefined ? str(linkedMsg["text"]) : "") ||
      "";
    const attachmentCount = linkedMsg !== undefined ? arr(linkedMsg["attachments"]).length : 0;
    const createdAt = isoTime(run["createdAt"] ?? linkedMsg?.["createdAt"]);
    const startsOwnTurn = run["freshContext"] === true || run["outputSchema"] !== undefined;
    return {
      runId,
      messageId,
      text,
      attachmentCount,
      queuePosition: sortPos,
      createdAt,
      startsOwnTurn,
    };
  });
  const canSendQueuedNow =
    activeRunId.length === 0 && thread["archivedAt"] == null && thread["deletedAt"] == null;
  const canPromoteQueuedToSteer =
    activeRunId.length > 0 &&
    (activeRunStatus === "running" || activeRunStatus === "preparing" || activeRunStatus === "starting");
  if (activeRunId.length === 0 && queuedRuns.length > 0 && queueHeld) {
    isRunning = false;
  }

  // Index plans by id.
  const plansById = new Map<string, Rec>();
  for (const p of arr(proj["plans"])) {
    const pr = rec(p);
    const pid = str(pr["id"]);
    if (pid.length > 0) plansById.set(pid, pr);
  }

  // Index runtime requests and turn-item request payloads (`user_input_request` / `approval_request`).
  // In T3 Code's v2 protocol, `runtimeRequests[]` holds status + responseCapability + resolved answers,
  // while the actual questions / approval prompt / reason / options live on the matching turn item.
  const runtimeRequestById = new Map<string, Rec>();
  for (const reqRaw of arr(proj["runtimeRequests"])) {
    const rr = rec(reqRaw);
    const rid = str(rr["id"]);
    if (rid.length > 0) runtimeRequestById.set(rid, rr);
  }

  const userInputItemByRequestId = new Map<string, Rec>();
  const approvalItemByRequestId = new Map<string, Rec>();
  const indexRequestTurnItems = (rows: unknown[]): void => {
    for (const rowRaw of rows) {
      const outer = rec(rowRaw);
      const inner = outer["item"] !== undefined && outer["item"] !== null ? rec(outer["item"]) : outer;
      const t = str(inner["type"]).toLowerCase();
      const rid = str(inner["requestId"]);
      if (rid.length === 0) continue;
      if (t === "user_input_request") {
        userInputItemByRequestId.set(rid, inner);
      } else if (t === "approval_request") {
        approvalItemByRequestId.set(rid, inner);
      }
    }
  };
  indexRequestTurnItems(arr(proj["turnItems"]));
  indexRequestTurnItems(arr(proj["visibleTurnItems"]));

  const parseQuestions = (rawList: unknown[]): PendingUserQuestionView[] => {
    const out: PendingUserQuestionView[] = [];
    for (const qRaw of rawList) {
      const q = rec(qRaw);
      const qid = str(q["id"], `q-${out.length}`);
      const qText = str(q["question"] ?? q["prompt"] ?? q["label"]);
      if (qText.length === 0) continue;
      const qOpts: PendingQuestionOptionView[] = [];
      for (const qoRaw of arr(q["options"])) {
        const qo = rec(qoRaw);
        const label = str(qo["label"] ?? qo["value"]);
        if (label.length === 0) continue;
        const optValue = typeof qo["value"] === "string" ? qo["value"] : label.trim();
        qOpts.push({
          label,
          description: str(qo["description"]),
          value: optValue,
          preview: str(qo["preview"]),
        });
      }
      const rawMin = q["minSelections"];
      const minSelections =
        typeof rawMin === "number" && Number.isFinite(rawMin) && rawMin > 0 ? Math.floor(rawMin) : 1;
      out.push({
        id: qid,
        header: str(q["header"]),
        question: qText,
        multiSelect: q["multiSelect"] === true || q["isMultiSelect"] === true,
        minSelections,
        allowCustomAnswer: q["allowCustomAnswer"] !== false,
        initialAnswer: str(q["initialAnswer"]),
        required: q["required"] !== false,
        options: qOpts,
      });
    }
    return out;
  };

  // Collect pending runtime requests (both tool approvals AND structured user_input questions).
  const pendingRequests: PendingRuntimeRequestView[] = [];
  const pendingByNodeId = new Map<string, PendingRuntimeRequestView>();
  for (const reqRaw of arr(proj["runtimeRequests"])) {
    const rr = rec(reqRaw);
    if (str(rr["status"]) !== "pending") continue;
    const requestId = str(rr["id"]);
    if (requestId.length === 0) continue;
    const kind = str(rr["kind"], "approval");
    if (kind === "auth_refresh" || kind === "dynamic_tool_call") continue;
    const payload = rec(rr["payload"]);
    const respCap = rec(rr["responseCapability"]);
    const responseCapability = str(respCap["type"], "live");

    if (kind === "user_input") {
      const uiItem = userInputItemByRequestId.get(requestId);
      const rawQuestions =
        uiItem !== undefined && arr(uiItem["questions"]).length > 0
          ? arr(uiItem["questions"])
          : arr(rr["questions"] ?? payload["questions"]);
      const questions = parseQuestions(rawQuestions);
      if (questions.length === 0) continue;
      const dismissible =
        str(uiItem?.["responseMode"]) === "message" || responseCapability === "message";
      const view: PendingRuntimeRequestView = {
        requestId,
        kind: "user_input",
        title:
          str(rr["title"]) ||
          (questions.length === 1 && questions[0].header.length > 0
            ? questions[0].header
            : "Question from agent"),
        detail: "",
        reason: str(respCap["reason"]) || str(rr["reason"] ?? payload["reason"]),
        canRespond: responseCapability !== "not_resumable",
        dismissible,
        responseCapability,
        options: [],
        questions,
      };
      pendingRequests.push(view);
      const nodeId = str(rr["nodeId"]);
      if (nodeId.length > 0) pendingByNodeId.set(nodeId, view);
      continue;
    }

    const apItem = approvalItemByRequestId.get(requestId);
    const detailText =
      str(apItem?.["prompt"]) ||
      str(rr["detail"]) ||
      str(payload["command"]) ||
      str(payload["detail"]) ||
      str(payload["description"]) ||
      str(rr["title"]) ||
      `${kind} requested`;

    const options: PendingApprovalOptionView[] = [];
    const rawOptions =
      apItem !== undefined && arr(apItem["options"]).length > 0
        ? arr(apItem["options"])
        : arr(rr["options"] ?? payload["options"]);
    for (const optRaw of rawOptions) {
      const opt = rec(optRaw);
      const decision = str(opt["decision"]);
      const label = str(opt["label"]);
      if (decision.length > 0 && label.length > 0) {
        options.push({ decision, label });
      }
    }
    if (options.length === 0) {
      options.push(
        { decision: "accept", label: "Allow once" },
        { decision: "acceptForSession", label: "Allow session" },
        { decision: "decline", label: "Decline" },
      );
    }

    const view: PendingRuntimeRequestView = {
      requestId,
      kind,
      title: str(apItem?.["appName"]) || str(rr["title"]) || (kind.length > 0 ? kind : "Approval needed"),
      detail: detailText,
      reason: str(apItem?.["reason"]) || str(rr["reason"] ?? payload["reason"]),
      canRespond: responseCapability === "live",
      dismissible: false,
      responseCapability,
      options,
      questions: [],
    };
    pendingRequests.push(view);
    const nodeId = str(rr["nodeId"]);
    if (nodeId.length > 0) pendingByNodeId.set(nodeId, view);
  }

  const items: ThreadTimelineItem[] = [];
  const seenMessageIds = new Set<string>();
  const turnRows =
    arr(proj["visibleTurnItems"]).length > 0 ? arr(proj["visibleTurnItems"]) : arr(proj["turnItems"]);

  let pendingTools: ToolCallDetailView[] = [];
  let pendingToolsTime = "";
  let pendingToolsRequestId = "";
  let activeToolLabel = "";

  const flushTools = (): void => {
    if (pendingTools.length === 0) return;
    const summary = summarizeToolGroup(pendingTools);
    if (summary.running) {
      activeToolLabel = summary.subtitle.length > 0 ? summary.subtitle : summary.title;
    }
    const firstId = pendingTools[0].id;
    items.push({
      id: `tg-${firstId}-${pendingTools.length}`,
      kind: "tool_group",
      title: summary.title,
      subtitle: summary.subtitle,
      text: "",
      createdAt: pendingToolsTime,
      displayTime: formatShortTimestamp(pendingToolsTime),
      streaming: summary.running,
      awaitingInput: pendingToolsRequestId.length > 0,
      requestId: pendingToolsRequestId,
      toolStatus: summary.status,
      icon: summary.icon,
      planId: "",
      toolCalls: pendingTools,
      attachments: [],
      attachmentItems: [],
    });
    pendingTools = [];
    pendingToolsTime = "";
    pendingToolsRequestId = "";
  };

  for (let idx = 0; idx < turnRows.length; idx++) {
    const outer = rec(turnRows[idx]);
    const item = outer["item"] !== undefined && outer["item"] !== null ? rec(outer["item"]) : outer;
    const type = str(item["type"]).toLowerCase();
    const itemId = str(item["id"]) || str(outer["sourceItemId"]);
    const nodeId = str(item["nodeId"]);
    const pendingForNode = nodeId.length > 0 ? pendingByNodeId.get(nodeId) : undefined;

    if (type === "user_message" || type === "assistant_message" || type === "system_message") {
      const mid = str(item["messageId"]);
      const msg = mid.length > 0 ? messagesById.get(mid) : undefined;
      if (mid.length > 0) seenMessageIds.add(mid);
      const role =
        str(msg?.["role"]) ||
        (type === "user_message" ? "user" : type === "assistant_message" ? "assistant" : "system");
      const text = str(msg?.["text"]) || str(item["text"]);
      const extracted = extractAttachmentViews(msg?.["attachments"] ?? item["attachments"]);
      if (text.length === 0 && extracted.items.length === 0 && msg?.["streaming"] !== true) continue;
      if (role === "user" && isSyntheticBackgroundNotice(item, msg, text)) {
        pendingTools.push({
          id: itemId || mid || `bg-${idx}`,
          icon: "command",
          title: compactText(text, 64) || "Background task completed",
          subtitle: "",
          status: "success",
          command: "",
          output: text,
          filePath: "",
        });
        if (pendingToolsTime.length === 0) {
          pendingToolsTime = isoTime(msg?.["createdAt"] ?? item["updatedAt"]);
        }
        continue;
      }
      flushTools();
      const createdAt = isoTime(msg?.["createdAt"] ?? item["updatedAt"]);
      items.push({
        id: itemId || mid || `msg-${items.length}`,
        kind: role === "user" ? "user" : role === "assistant" ? "assistant" : "system",
        title: role === "user" ? "You" : role === "assistant" ? "Assistant" : "System",
        subtitle: "",
        text,
        createdAt,
        displayTime: formatShortTimestamp(createdAt),
        streaming: msg?.["streaming"] === true,
        awaitingInput: pendingForNode !== undefined,
        requestId: pendingForNode?.requestId ?? "",
        toolStatus: "",
        icon: "tool",
        planId: "",
        toolCalls: [],
        attachments: extracted.names,
        attachmentItems: extracted.items,
      });
      continue;
    }

    if (type === "reasoning" || type === "thinking" || type === "thought" || type.includes("reason")) {
      const thoughtText =
        str(item["text"]) ||
        str(item["preview"]) ||
        str(item["summary"]) ||
        str(item["reasoning"]);
      const st = str(item["status"]).toLowerCase();
      const streaming = st === "running" || st === "in_progress" || st === "streaming";
      if (thoughtText.length === 0 && !streaming) continue;
      if (streaming) activeToolLabel = "Thinking…";
      pendingTools.push({
        id: itemId || `think-${idx}`,
        icon: "thinking",
        title: streaming ? "Thinking…" : "Thought",
        subtitle: compactText(thoughtText, 72),
        status: streaming ? "running" : "success",
        command: "",
        output: thoughtText.length > 4000 ? `${thoughtText.slice(0, 4000)}\n… (truncated)` : thoughtText,
        filePath: "",
      });
      if (pendingToolsTime.length === 0) {
        pendingToolsTime = isoTime(item["updatedAt"] ?? item["startedAt"]);
      }
      continue;
    }

    if (
      type.includes("tool") ||
      type === "command_execution" ||
      type === "file_change" ||
      type === "mcp_tool_call" ||
      type === "web_search" ||
      type === "subagent"
    ) {
      const detail = buildToolCallDetail(item, itemId, idx);
      pendingTools.push(detail);
      if (pendingToolsTime.length === 0) {
        pendingToolsTime = isoTime(item["updatedAt"] ?? item["startedAt"]);
      }
      if (pendingForNode !== undefined) {
        pendingToolsRequestId = pendingForNode.requestId;
      }
      continue;
    }

    if (type.includes("plan")) {
      flushTools();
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
      const createdAt = isoTime(plan?.["updatedAt"] ?? item["updatedAt"]);
      items.push({
        id: itemId || planId || `plan-${items.length}`,
        kind: "plan",
        title: extractPlanTitle(planText, "Proposed Plan"),
        subtitle: str(plan?.["status"]),
        text: planText,
        createdAt,
        displayTime: formatShortTimestamp(createdAt),
        streaming: false,
        awaitingInput: pendingForNode !== undefined,
        requestId: pendingForNode?.requestId ?? "",
        toolStatus: str(plan?.["status"]),
        icon: "edit",
        planId: planId || itemId,
        toolCalls: [],
        attachments: [],
        attachmentItems: [],
      });
      continue;
    }

    if (type === "user_input_request") {
      const reqId = str(item["requestId"]);
      const rr = reqId.length > 0 ? runtimeRequestById.get(reqId) : undefined;
      const rrStatus = str(rr?.["status"]);
      // Pending questions are rendered in the dedicated interactive card docked above the Composer.
      if (rrStatus === "pending") continue;
      const parsedQuestions = parseQuestions(arr(item["questions"]));
      const qaObj = rec(item["questionAnswer"]);
      const rawAnswers =
        qaObj["answers"] !== undefined && qaObj["answers"] !== null
          ? rec(qaObj["answers"])
          : rr?.["answers"] !== undefined && rr["answers"] !== null
            ? rec(rr["answers"])
            : {};
      const lines: string[] = [];
      const answerPreviews: string[] = [];
      for (const q of parsedQuestions) {
        const ansVal = rawAnswers[q.id];
        let ansStr = "";
        if (Array.isArray(ansVal)) {
          ansStr = ansVal.filter((v): v is string => typeof v === "string" && v.trim().length > 0).join(", ");
        } else if (typeof ansVal === "string") {
          ansStr = ansVal.trim();
        }
        // Map option value back to label when possible for readability.
        if (ansStr.length > 0 && !Array.isArray(ansVal)) {
          const matched = q.options.find((o) => o.value === ansStr);
          if (matched !== undefined) ansStr = matched.label;
        } else if (Array.isArray(ansVal)) {
          ansStr = ansVal
            .filter((v): v is string => typeof v === "string" && v.trim().length > 0)
            .map((v) => q.options.find((o) => o.value === v)?.label ?? v)
            .join(", ");
        }
        if (ansStr.length > 0) {
          answerPreviews.push(ansStr);
          lines.push(`Q: ${q.question}\nA: ${ansStr}`);
        } else if (q.question.length > 0) {
          lines.push(`Q: ${q.question}`);
        }
      }
      if (lines.length === 0) continue;
      flushTools();
      const createdAt = isoTime(rr?.["resolvedAt"] ?? item["updatedAt"] ?? item["startedAt"]);
      const summarySubtitle =
        answerPreviews.length > 0
          ? compactText(answerPreviews.join(" · "), 72)
          : rrStatus === "cancelled" || rrStatus === "expired"
            ? "Dismissed"
            : "";
      items.push({
        id: itemId || (reqId.length > 0 ? `qa-${reqId}` : `qa-${items.length}`),
        kind: "question_answer",
        title: parsedQuestions.length === 1 && parsedQuestions[0].header.length > 0
          ? parsedQuestions[0].header
          : "Answered question",
        subtitle: summarySubtitle,
        text: lines.join("\n\n"),
        createdAt,
        displayTime: formatShortTimestamp(createdAt),
        streaming: false,
        awaitingInput: false,
        requestId: reqId,
        toolStatus: rrStatus || "resolved",
        icon: "agent",
        planId: "",
        toolCalls: [],
        attachments: [],
        attachmentItems: [],
      });
      continue;
    }

    if (type === "notification") {
      // Fold background task / system notifications into the collapsed activity strip (upstream parity).
      const notifText =
        str(item["summary"]) || str(item["detail"]) || str(item["title"]) || str(item["message"]);
      if (notifText.length === 0) continue;
      const outcome = str(item["outcome"]).toLowerCase();
      pendingTools.push({
        id: itemId || `notif-${idx}`,
        icon: "command",
        title: compactText(notifText, 64),
        subtitle: "",
        status: outcome === "failed" ? "failure" : "success",
        command: "",
        output: str(item["detail"]) || notifText,
        filePath: "",
      });
      if (pendingToolsTime.length === 0) {
        pendingToolsTime = isoTime(item["updatedAt"] ?? item["startedAt"]);
      }
      continue;
    }

    if (type === "context_compaction" || type === "context_handoff") {
      flushTools();
      const notifText = str(item["detail"]) || str(item["title"]) || str(item["message"]);
      if (notifText.length === 0) continue;
      const createdAt = isoTime(item["updatedAt"]);
      items.push({
        id: itemId || `sys-${items.length}`,
        kind: "divider",
        title: str(item["title"], type === "context_compaction" ? "Context compacted" : "Context handoff"),
        subtitle: "",
        text: notifText,
        createdAt,
        displayTime: formatShortTimestamp(createdAt),
        streaming: false,
        awaitingInput: false,
        requestId: "",
        toolStatus: "",
        icon: "tool",
        planId: "",
        toolCalls: [],
        attachments: [],
        attachmentItems: [],
      });
    }
  }

  flushTools();

  // Only fall back to raw `messages` when the snapshot had no `turnItems` at all;
  // when `visibleTurnItems` / `turnItems` exist, unreferenced raw messages are intentionally hidden
  // (e.g. internal background-task wake-up records).
  if (turnRows.length === 0) {
    for (const m of rawMessages) {
      const mr = rec(m);
      const mid = str(mr["id"]);
      if (mid.length > 0 && (seenMessageIds.has(mid) || queuedRunMessageIds.has(mid))) continue;
      const role = str(mr["role"], "assistant");
      const text = str(mr["text"]);
      const extracted = extractAttachmentViews(mr["attachments"]);
      if (text.length === 0 && extracted.items.length === 0 && mr["streaming"] !== true) continue;
      if (role === "user" && isSyntheticBackgroundNotice(mr, mr, text)) continue;
      const createdAt = isoTime(mr["createdAt"]);
      items.push({
        id: mid || `fallback-msg-${items.length}`,
        kind: role === "user" ? "user" : role === "assistant" ? "assistant" : "system",
        title: role === "user" ? "You" : role === "assistant" ? "Assistant" : "System",
        subtitle: "",
        text,
        createdAt,
        displayTime: formatShortTimestamp(createdAt),
        streaming: mr["streaming"] === true,
        awaitingInput: false,
        requestId: "",
        toolStatus: "",
        icon: "tool",
        planId: "",
        toolCalls: [],
        attachments: extracted.names,
        attachmentItems: extracted.items,
      });
    }
  }

  return {
    id,
    title,
    projectId,
    branch,
    worktreePath,
    isRunning,
    activeRunId,
    activeToolLabel,
    modelProvider,
    modelProviderInstanceId,
    modelId,
    modelDisplayName: extractShortModelName(modelId),
    effort,
    runtimeMode,
    interactionMode,
    items,
    pendingRequests,
    queuedRuns,
    queueHeld,
    canSendQueuedNow,
    canPromoteQueuedToSteer,
  };
}

// ---- Server overview (providers + usage) ----

function extractUsageWindows(windowsRaw: unknown): UsageBucketView[] {
  const buckets: UsageBucketView[] = [];
  for (const wRaw of arr(windowsRaw)) {
    const w = rec(wRaw);
    const label = str(w["label"] ?? w["name"] ?? w["kind"], "Window");
    const resetsAt = isoTime(w["resetsAt"]);
    const rawPct = w["usedPercent"] ?? w["percentUsed"];
    if (typeof rawPct === "number" && Number.isFinite(rawPct)) {
      buckets.push({
        label,
        used: Math.max(0, Math.min(100, Math.round(rawPct))),
        limit: 100,
        unit: "%",
        resetsAt,
      });
    } else {
      buckets.push({
        label,
        used: num(w["used"]),
        limit: Math.max(1, num(w["limit"], 100)),
        unit: str(w["unit"], "units"),
        resetsAt,
      });
    }
  }
  return buckets;
}

export function projectServerOverview(configRaw: unknown): ServerOverviewView {
  const cfg = rec(configRaw);
  const providers: ProviderInfoView[] = [];
  const usage: UsageSummaryView[] = [];
  const capabilityProfiles = rec(cfg["modelCapabilityProfiles"]);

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
      const caps = rec(m["capabilities"]);
      const profileId = str(caps["optionProfileId"]);
      const rawDescriptors =
        arr(caps["optionDescriptors"]).length > 0
          ? arr(caps["optionDescriptors"])
          : profileId.length > 0
            ? arr(capabilityProfiles[profileId])
            : [];

      let effortOptionId = "";
      const effortChoices: EffortChoiceView[] = [];
      const effortOptions: string[] = [];

      // 1. Dynamic server option descriptors (supports effort / reasoningEffort / thought_level / xhigh / max / etc.)
      for (const descRaw of rawDescriptors) {
        const desc = rec(descRaw);
        if (str(desc["type"]) !== "select") continue;
        const descId = str(desc["id"]);
        const descRole = str(desc["role"]);
        if (descRole === "reasoning" || REASONING_OPTION_IDS.has(descId)) {
          effortOptionId = descId || "effort";
          for (const optRaw of arr(desc["options"])) {
            const opt = rec(optRaw);
            const oid = str(opt["id"] ?? opt["value"]);
            if (oid.length === 0 || effortOptions.includes(oid)) continue;
            effortOptions.push(oid);
            effortChoices.push({
              id: oid,
              label: str(opt["label"], formatEffortFallbackLabel(oid)),
            });
          }
          break;
        }
      }

      // 2. Legacy fallback if server sent `reasoningEffortLevels` / `effortLevels` directly
      if (effortChoices.length === 0) {
        for (const lvl of arr(caps["reasoningEffortLevels"] ?? m["effortLevels"])) {
          const val = typeof lvl === "string" ? lvl : str(rec(lvl)["value"] ?? rec(lvl)["id"]);
          if (val.length === 0 || effortOptions.includes(val)) continue;
          const lbl = typeof lvl === "string" ? formatEffortFallbackLabel(val) : str(rec(lvl)["label"], formatEffortFallbackLabel(val));
          effortOptionId = "effort";
          effortOptions.push(val);
          effortChoices.push({ id: val, label: lbl });
        }
      }

      models.push({
        id,
        name: str(m["name"] ?? m["displayName"], id),
        effortOptionId,
        effortOptions,
        effortChoices,
      });
    }
    const defaultModel = str(p["defaultModel"]) || (models.length > 0 ? models[0].id : "");
    providers.push({ instanceId, driver, displayName, defaultModel, models });

    // Extract live subscription quota windows from `provider.usageLimits.windows`!
    const limits = rec(p["usageLimits"]);
    const providerBuckets = extractUsageWindows(limits["windows"]);
    if (providerBuckets.length > 0) {
      const auth = rec(p["auth"]);
      const accountSubtitle =
        str(auth["email"]) || str(auth["plan"]) || str(auth["accountLabel"]) || driver;
      usage.push({
        provider: displayName,
        model: accountSubtitle,
        buckets: providerBuckets,
      });
    }
  }

  for (const srcRaw of arr(cfg["usageLimitSources"])) {
    const s = rec(srcRaw);
    const srcLabel = str(s["label"] ?? s["displayName"] ?? s["driver"] ?? s["providerInstanceId"], "Provider");
    const accounts = arr(s["accounts"]);
    if (accounts.length > 0) {
      for (const accRaw of accounts) {
        const acc = rec(accRaw);
        const accLimits = rec(acc["usageLimits"]);
        const accBuckets = extractUsageWindows(accLimits["windows"]);
        if (accBuckets.length > 0) {
          const accDriver = str(acc["driver"], srcLabel);
          const accSub = str(acc["email"] ?? acc["plan"], srcLabel);
          usage.push({
            provider: accDriver === srcLabel ? srcLabel : `${accDriver} (${srcLabel})`,
            model: accSub,
            buckets: accBuckets,
          });
        }
      }
    } else {
      const directBuckets = extractUsageWindows(s["windows"] ?? s["buckets"] ?? rec(s["usageLimits"])["windows"]);
      if (directBuckets.length > 0) {
        usage.push({
          provider: srcLabel,
          model: str(s["planName"] ?? s["accountLabel"]),
          buckets: directBuckets,
        });
      }
    }
  }

  return {
    hostname: str(cfg["hostname"] ?? rec(cfg["environment"])["label"]),
    cwd: str(cfg["cwd"]),
    providers,
    usage,
  };
}

export function projectUsageAnalytics(raw: unknown, days: number): UsageAnalyticsView {
  const root = rec(raw);
  const buckets = arr(root["buckets"]);
  let totalCostUsd = 0;
  let totalTokens = 0;
  let inputTokens = 0;
  let outputTokens = 0;
  let cacheReadTokens = 0;
  let sessions = 0;

  const byProvider = new Map<string, { costUsd: number; totalTokens: number; sessions: number }>();
  const byModel = new Map<
    string,
    {
      provider: string;
      model: string;
      costUsd: number;
      totalTokens: number;
      inputTokens: number;
      outputTokens: number;
      cacheReadTokens: number;
    }
  >();

  for (const sRaw of arr(root["sources"])) {
    const sr = rec(sRaw);
    sessions += num(sr["distinctSessions"]);
  }

  for (const bRaw of buckets) {
    const b = rec(bRaw);
    const provider = str(b["provider"], "other");
    const model = str(b["model"], "unknown");
    const totals = rec(b["totals"]);
    const uncached = num(totals["uncachedInputTokens"]);
    const cached = num(totals["cachedInputTokens"]);
    const cacheCreate = num(totals["cacheCreationTokens"]);
    const out = num(totals["outputTokens"]);
    const bInput = uncached + cached + cacheCreate;
    const bTotal = bInput + out;
    const cost = num(b["costUsd"]);
    const bSessions = num(b["sessions"]);

    totalCostUsd += cost;
    totalTokens += bTotal;
    inputTokens += bInput;
    outputTokens += out;
    cacheReadTokens += cached;

    const pAcc = byProvider.get(provider) ?? { costUsd: 0, totalTokens: 0, sessions: 0 };
    pAcc.costUsd += cost;
    pAcc.totalTokens += bTotal;
    pAcc.sessions += bSessions;
    byProvider.set(provider, pAcc);

    const mKey = `${provider}\0${model}`;
    const mAcc = byModel.get(mKey) ?? {
      provider,
      model,
      costUsd: 0,
      totalTokens: 0,
      inputTokens: 0,
      outputTokens: 0,
      cacheReadTokens: 0,
    };
    mAcc.costUsd += cost;
    mAcc.totalTokens += bTotal;
    mAcc.inputTokens += bInput;
    mAcc.outputTokens += out;
    mAcc.cacheReadTokens += cached;
    byModel.set(mKey, mAcc);
  }

  const providers: UsageProviderBreakdownView[] = [...byProvider.entries()]
    .map(([provider, v]) => ({
      provider,
      costUsd: v.costUsd,
      totalTokens: v.totalTokens,
      sessions: v.sessions,
    }))
    .sort((a, b) => (b.costUsd !== a.costUsd ? b.costUsd - a.costUsd : b.totalTokens - a.totalTokens));

  const models: UsageModelBreakdownView[] = [...byModel.values()]
    .sort((a, b) => (b.costUsd !== a.costUsd ? b.costUsd - a.costUsd : b.totalTokens - a.totalTokens))
    .slice(0, 20);

  if (sessions === 0) {
    for (const p of providers) sessions += p.sessions;
  }

  return {
    days,
    totalCostUsd,
    totalTokens,
    inputTokens,
    outputTokens,
    cacheReadTokens,
    sessions,
    providers,
    models,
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

/** Parse a unified git diff (`diff --git ...`) into file summaries + structured per-file hunks. */
export function parseUnifiedDiff(patch: string): ThreadDiffBundleView {
  if (!patch || patch.trim().length === 0) {
    return { files: [], diffs: [] };
  }
  const rawLines = patch.split("\n");
  const files: GitChangedFileView[] = [];
  const diffs: FileDiffView[] = [];

  let curPath = "";
  let curOldPath = "";
  let curKind: DiffFileKind = "modified";
  let curAdds = 0;
  let curDels = 0;
  let curLines: DiffLineView[] = [];
  let oldNum = 0;
  let newNum = 0;

  const flush = (): void => {
    if (curPath.length === 0) return;
    files.push({
      path: curPath,
      oldPath: curOldPath,
      kind: curKind,
      additions: curAdds,
      deletions: curDels,
    });
    diffs.push({ path: curPath, lines: curLines });
    curPath = "";
    curOldPath = "";
    curKind = "modified";
    curAdds = 0;
    curDels = 0;
    curLines = [];
  };

  for (const line of rawLines) {
    if (line.startsWith("diff --git ")) {
      flush();
      const match = /^diff --git a\/(.+) b\/(.+)$/.exec(line);
      if (match) {
        curOldPath = match[1];
        curPath = match[2];
        if (curOldPath !== curPath) curKind = "renamed";
      }
      continue;
    }
    if (line.startsWith("new file mode")) {
      curKind = "added";
      continue;
    }
    if (line.startsWith("deleted file mode")) {
      curKind = "deleted";
      continue;
    }
    if (line.startsWith("+++ b/") && curPath.length === 0) {
      curPath = line.slice(6);
      continue;
    }
    if (line.startsWith("--- ") || line.startsWith("+++ ") || line.startsWith("index ")) {
      continue;
    }
    if (line.startsWith("@@")) {
      const hm = /^@@ -(\d+)(?:,\d+)? \+(\d+)(?:,\d+)? @@/.exec(line);
      oldNum = hm ? Number(hm[1]) : 1;
      newNum = hm ? Number(hm[2]) : 1;
      curLines.push({ kind: "hunk", oldNumber: 0, newNumber: 0, text: line });
      continue;
    }
    if (curPath.length === 0) continue;
    if (line.startsWith("+")) {
      curAdds++;
      curLines.push({ kind: "added", oldNumber: 0, newNumber: newNum++, text: line.slice(1) });
    } else if (line.startsWith("-")) {
      curDels++;
      curLines.push({ kind: "deleted", oldNumber: oldNum++, newNumber: 0, text: line.slice(1) });
    } else if (line.startsWith(" ")) {
      curLines.push({ kind: "context", oldNumber: oldNum++, newNumber: newNum++, text: line.slice(1) });
    }
  }
  flush();
  return { files, diffs };
}

/** Compact LCS line diff producing hunk headers + context/added/deleted rows for native DiffReviewView. */
export function buildLineDiff(path: string, oldContents: string, newContents: string): FileDiffView {
  const oldLines = oldContents.length === 0 ? [] : oldContents.split("\n");
  const newLines = newContents.length === 0 ? [] : newContents.split("\n");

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
      url: str(p["url"] ?? p["htmlUrl"]),
      repository: str(p["repository"] ?? p["repo"]),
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
      url: str(item["url"] ?? item["htmlUrl"]),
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

// ---- Settings v5 projectors (Server Settings, Providers, MCP, Scheduled Tasks, Archive) ----

export interface ServerProviderStatusView {
  readonly instanceId: string;
  readonly driver: string;
  readonly displayName: string;
  readonly enabled: boolean;
  readonly installed: boolean;
  readonly authStatus: string;
  readonly authEmail: string;
  readonly canAuthenticate: boolean;
  readonly canLogout: boolean;
  readonly modelCount: number;
  readonly defaultModel: string;
  readonly documentationUrl: string;
}

export interface McpServerView {
  readonly name: string;
  readonly transport: string;
  readonly target: string;
  readonly enabled: boolean;
  readonly disabledForAgents: boolean;
  readonly source: "t3" | "agent";
}

export interface ServerSettingsView {
  readonly serverVersion: string;
  readonly environmentName: string;
  readonly managedOrganization: string;
  readonly lockedSettings: readonly string[];

  // Threads
  readonly defaultThreadEnvMode: "" | "local" | "worktree";
  readonly defaultRuntimeMode: "approval-required" | "auto-accept-edits" | "auto" | "full-access";
  readonly responseStreamingMode: "turn" | "paragraph";
  readonly enableAgentBrowserAccess: boolean;
  readonly autoResumeLimitedThreads: boolean;
  readonly snoozeLimitedThreads: boolean;
  readonly sidebarAutoSettleOnMerge: boolean;
  readonly sidebarAutoSettleAfterDays: number | null;
  readonly sidebarAutoSettleKeepPullRequests: boolean;
  readonly promptSuggestionsEnabled: boolean;

  // Source control & issues
  readonly removeAgentCreditsOnMerge: boolean;
  readonly defaultAutoPull: boolean;
  readonly ghqCloneLayout: boolean;
  readonly pullRequestMergeMethod: "" | "merge" | "squash" | "rebase";
  readonly reviewGuidesEnabled: boolean;
  readonly sourceControlWritingStyleMode: string;
  readonly sourceControlFollowTemplates: boolean;

  // Worktrees
  readonly newWorktreesStartFromOrigin: boolean;
  readonly worktreeSubmodules: "" | "recursive" | "top-level" | "none";
  readonly branchNamingMode: "static" | "semantic" | "custom";
  readonly branchNamePrefix: string;
  readonly branchNameInstructions: string;
  readonly worktreesDirectory: string;

  // Maintenance & Access
  readonly enableProviderUpdateChecks: boolean;
  readonly continueThreadsAfterServerUpdate: boolean;
  readonly keepAwakeWhileAgentsWork: boolean;
  readonly requireConnectDeviceApproval: boolean;
  readonly enablePreviewTunnel: boolean;

  // Server Labs / Betas
  readonly threadGroupsEnabled: boolean;
  readonly fastWorktreeCheckout: boolean;
  readonly backgroundCompactionEnabled: boolean;
  readonly workflowsEnabled: boolean;
  readonly agentFeedbackMode: "off" | "on-request" | "auto";
  readonly idleCompaction: string;

  // MCP & Tools
  readonly mcpGatewayEnabled: boolean;
  readonly mcpServers: readonly McpServerView[];
  readonly disabledSkills: readonly string[];

  // Providers
  readonly providers: readonly ServerProviderStatusView[];
}

export interface ScheduledTaskView {
  readonly id: string;
  readonly title: string;
  readonly prompt: string;
  readonly projectId: string;
  readonly scheduleKind: string;
  readonly scheduleSummary: string;
  readonly enabled: boolean;
  readonly threadMode: string;
  readonly nextRunAt: string;
  readonly lastRunError: string;
  readonly blockedByPolicy: string;
}

export interface ArchivedThreadView {
  readonly id: string;
  readonly projectId: string;
  readonly projectTitle: string;
  readonly title: string;
  readonly branch: string;
  readonly archivedAt: string;
  readonly updatedAt: string;
}

function bool(value: unknown, fallback = false): boolean {
  return typeof value === "boolean" ? value : fallback;
}

export function projectServerSettings(configRaw: unknown, settingsOverride?: unknown): ServerSettingsView {
  const cfg = rec(configRaw);
  const env = rec(cfg["environment"]);
  const settings = rec(settingsOverride ?? cfg["settings"]);
  const policy = rec(cfg["managedPolicy"]);

  const lockedSettings: string[] = [];
  for (const item of arr(policy["lockedSettings"])) {
    if (typeof item === "string" && item.length > 0) lockedSettings.push(item);
  }

  const rawEnvMode = str(settings["defaultThreadEnvMode"]);
  const defaultThreadEnvMode: "" | "local" | "worktree" =
    rawEnvMode === "local" || rawEnvMode === "worktree" ? rawEnvMode : "";

  const rawRt = str(settings["defaultRuntimeMode"], "full-access");
  const defaultRuntimeMode: "approval-required" | "auto-accept-edits" | "auto" | "full-access" =
    rawRt === "approval-required" || rawRt === "auto-accept-edits" || rawRt === "auto" || rawRt === "full-access"
      ? rawRt
      : "full-access";

  const rawStream = str(settings["responseStreamingMode"], "paragraph");
  const responseStreamingMode: "turn" | "paragraph" = rawStream === "turn" ? "turn" : "paragraph";

  const rawAfterDays = settings["sidebarAutoSettleAfterDays"];
  const sidebarAutoSettleAfterDays =
    typeof rawAfterDays === "number" && Number.isFinite(rawAfterDays) ? Math.round(rawAfterDays) : null;

  const rawMerge = str(settings["pullRequestMergeMethod"]);
  const pullRequestMergeMethod: "" | "merge" | "squash" | "rebase" =
    rawMerge === "merge" || rawMerge === "squash" || rawMerge === "rebase" ? rawMerge : "";

  const writingStyle = rec(settings["sourceControlWritingStyle"]);

  const rawSub = str(settings["worktreeSubmodules"]);
  const worktreeSubmodules: "" | "recursive" | "top-level" | "none" =
    rawSub === "recursive" || rawSub === "top-level" || rawSub === "none" ? rawSub : "";

  const rawBranchMode = str(settings["branchNamingMode"], "semantic");
  const branchNamingMode: "static" | "semantic" | "custom" =
    rawBranchMode === "static" || rawBranchMode === "custom" ? rawBranchMode : "semantic";

  const feedback = rec(settings["agentFeedback"]);
  const rawFeedback = str(feedback["mode"], "off");
  const agentFeedbackMode: "off" | "on-request" | "auto" =
    rawFeedback === "on-request" || rawFeedback === "auto" ? rawFeedback : "off";

  const disabledMcpSet = new Set<string>();
  for (const name of arr(settings["disabledAgentMcpServers"])) {
    if (typeof name === "string" && name.length > 0) disabledMcpSet.add(name);
  }

  const mcpServers: McpServerView[] = [];
  const rawMcpMap = rec(settings["mcpServers"]);
  for (const [name, rawCfg] of Object.entries(rawMcpMap)) {
    const m = rec(rawCfg);
    const transport = rec(m["transport"]);
    const tType = str(transport["type"] ?? m["type"], "stdio");
    const target =
      str(transport["url"] ?? m["url"]) ||
      [str(transport["command"] ?? m["command"]), ...arr(transport["args"] ?? m["args"]).map((a) => str(a))]
        .filter((s) => s.length > 0)
        .join(" ");
    mcpServers.push({
      name,
      transport: tType,
      target,
      enabled: m["enabled"] !== false,
      disabledForAgents: disabledMcpSet.has(name),
      source: "t3",
    });
  }

  const disabledSkills: string[] = [];
  for (const sk of arr(settings["disabledSkills"])) {
    if (typeof sk === "string" && sk.length > 0) disabledSkills.push(sk);
  }

  const providers: ServerProviderStatusView[] = [];
  for (const pRaw of arr(cfg["providers"])) {
    const p = rec(pRaw);
    const instanceId = str(p["instanceId"]);
    if (instanceId.length === 0) continue;
    const auth = rec(p["auth"]);
    const setup = rec(p["setup"]);
    const models = arr(p["models"]);
    const driver = str(p["driver"]);
    providers.push({
      instanceId,
      driver,
      displayName: str(p["displayName"], driver || instanceId),
      enabled: p["enabled"] !== false,
      installed: p["installed"] !== false,
      authStatus: str(auth["status"], "unknown"),
      authEmail: str(auth["email"]),
      canAuthenticate: setup["canAuthenticate"] === true,
      canLogout: auth["canLogout"] === true || setup["canAuthenticate"] === true,
      modelCount: models.length,
      defaultModel: str(p["defaultModel"]),
      documentationUrl: str(setup["documentationUrl"]),
    });
  }

  return {
    serverVersion: str(env["serverVersion"] ?? cfg["serverVersion"]),
    environmentName: str(settings["environmentName"] ?? env["label"]),
    managedOrganization: str(policy["organization"]),
    lockedSettings,

    defaultThreadEnvMode,
    defaultRuntimeMode,
    responseStreamingMode,
    enableAgentBrowserAccess: bool(settings["enableAgentBrowserAccess"], true),
    autoResumeLimitedThreads: bool(settings["autoResumeLimitedThreads"], false),
    snoozeLimitedThreads: bool(settings["snoozeLimitedThreads"], false),
    sidebarAutoSettleOnMerge: bool(settings["sidebarAutoSettleOnMerge"], false),
    sidebarAutoSettleAfterDays,
    sidebarAutoSettleKeepPullRequests: bool(settings["sidebarAutoSettleKeepPullRequests"], true),
    promptSuggestionsEnabled: bool(settings["promptSuggestionsEnabled"], true),

    removeAgentCreditsOnMerge: bool(settings["removeAgentCreditsOnMerge"], false),
    defaultAutoPull: bool(settings["defaultAutoPull"], false),
    ghqCloneLayout: bool(settings["ghqCloneLayout"], false),
    pullRequestMergeMethod,
    reviewGuidesEnabled: bool(settings["reviewGuidesEnabled"], false),
    sourceControlWritingStyleMode: str(writingStyle["mode"], "default"),
    sourceControlFollowTemplates: bool(writingStyle["followChangeRequestTemplates"], true),

    newWorktreesStartFromOrigin: bool(settings["newWorktreesStartFromOrigin"], true),
    worktreeSubmodules,
    branchNamingMode,
    branchNamePrefix: str(settings["branchNamePrefix"]),
    branchNameInstructions: str(settings["branchNameInstructions"]),
    worktreesDirectory: str(settings["worktreesDirectory"]),

    enableProviderUpdateChecks: bool(settings["enableProviderUpdateChecks"], true),
    continueThreadsAfterServerUpdate: bool(settings["continueThreadsAfterServerUpdate"], true),
    keepAwakeWhileAgentsWork: bool(settings["keepAwakeWhileAgentsWork"], false),
    requireConnectDeviceApproval: bool(settings["requireConnectDeviceApproval"], false),
    enablePreviewTunnel: bool(settings["enablePreviewTunnel"], false),

    threadGroupsEnabled: bool(settings["threadGroupsEnabled"], false),
    fastWorktreeCheckout: bool(settings["fastWorktreeCheckout"], false),
    backgroundCompactionEnabled: bool(settings["backgroundCompactionEnabled"], false),
    workflowsEnabled: bool(settings["workflowsEnabled"], false),
    agentFeedbackMode,
    idleCompaction: str(
      settings["idleCompaction"],
      settings["compactIdleThreads"] === true ? "beforeCacheExpires" : "onReturn",
    ),

    mcpGatewayEnabled: bool(settings["mcpGatewayEnabled"], false),
    mcpServers,
    disabledSkills,

    providers,
  };
}

export function projectScheduledTasks(raw: unknown): ScheduledTaskView[] {
  const r = rec(raw);
  const out: ScheduledTaskView[] = [];
  for (const tRaw of arr(r["tasks"] ?? r["items"])) {
    const t = rec(tRaw);
    const id = str(t["id"]);
    if (id.length === 0) continue;
    const sched = rec(t["schedule"]);
    const kind = str(sched["type"] ?? sched["kind"], "interval");
    let summary = kind;
    if (kind === "interval") {
      const mins = num(sched["everyMinutes"] ?? sched["intervalMinutes"], 60);
      summary = mins >= 60 ? `Every ${Math.round(mins / 60)}h` : `Every ${mins}m`;
    } else if (kind === "daily") {
      summary = `Daily at ${str(sched["time"], "09:00")}`;
    } else if (kind === "weekly") {
      summary = `Weekly at ${str(sched["time"], "09:00")}`;
    } else if (kind === "once") {
      summary = `Once at ${str(sched["runAt"])}`;
    } else if (kind === "cron") {
      summary = `Cron: ${str(sched["expression"])}`;
    } else if (kind === "webhook") {
      summary = "Webhook trigger";
    }
    out.push({
      id,
      title: str(t["title"], "Untitled task"),
      prompt: str(t["prompt"]),
      projectId: str(t["projectId"]),
      scheduleKind: kind,
      scheduleSummary: summary,
      enabled: t["enabled"] !== false,
      threadMode: str(t["threadMode"], "new_thread"),
      nextRunAt: isoTime(t["nextRunAt"]),
      lastRunError: str(t["lastRunError"]),
      blockedByPolicy: str(t["blockedByPolicy"]),
    });
  }
  return out;
}

export function projectArchivedThreads(raw: unknown): ArchivedThreadView[] {
  const r = rec(raw);
  const projectNames = new Map<string, string>();
  for (const pRaw of arr(r["projects"])) {
    const p = rec(pRaw);
    const pid = str(p["id"]);
    if (pid.length > 0) projectNames.set(pid, str(p["title"], pid));
  }
  const out: ArchivedThreadView[] = [];
  const rawThreads = arr(r["threads"] ?? r["archivedThreads"]);
  for (const tRaw of rawThreads) {
    const t = rec(tRaw);
    const id = str(t["id"]);
    if (id.length === 0) continue;
    const archivedAt = isoTime(t["archivedAt"]);
    if (archivedAt.length === 0) continue;
    const pid = str(t["projectId"]);
    out.push({
      id,
      projectId: pid,
      projectTitle: projectNames.get(pid) ?? "Workspace",
      title: str(t["title"], "Untitled thread"),
      branch: str(t["branch"]),
      archivedAt,
      updatedAt: isoTime(t["updatedAt"]),
    });
  }
  return out;
}

// ---- Zero-copy Shell projection (replaces JSON.stringify -> JSON.parse roundtrip) ----

const SHELL_BUSY_STATUSES: ReadonlySet<string> = new Set([
  "preparing",
  "queued",
  "running",
  "waiting",
]);

function formatShellRelativeTime(iso: string): string {
  if (iso.length === 0) return "";
  const ms = Date.parse(iso);
  if (!Number.isFinite(ms)) return "";
  const diffSec = Math.max(0, Math.floor((Date.now() - ms) / 1000));
  if (diffSec < 60) return "now";
  const diffMin = Math.floor(diffSec / 60);
  if (diffMin < 60) return `${diffMin}m`;
  const diffHr = Math.floor(diffMin / 60);
  if (diffHr < 24) return `${diffHr}h`;
  const diffDay = Math.floor(diffHr / 24);
  if (diffDay < 7) return `${diffDay}d`;
  const d = new Date(ms);
  return `${d.getMonth() + 1}/${d.getDate()}`;
}

function normalizeShellThreadStatus(
  raw: string,
  hasError: boolean,
  settled: boolean,
  archived: boolean,
): ThreadStatusView {
  if (archived) return "archived";
  const lowered = raw.toLowerCase();
  if (SHELL_BUSY_STATUSES.has(lowered)) {
    return lowered as ThreadStatusView;
  }
  if (lowered === "failed" || lowered === "error" || hasError) {
    return "error";
  }
  if (settled || lowered === "settled") {
    return "settled";
  }
  return "idle";
}

function firstNonEmptyString(record: Rec, keys: readonly string[]): string {
  for (let i = 0; i < keys.length; i++) {
    const v = record[keys[i]];
    if (typeof v === "string" && v.length > 0) return v;
  }
  return "";
}

export function projectShellView(
  environmentId: string,
  status: string,
  generation: number,
  snapshotRaw: unknown,
  error: string | null,
): ShellView {
  if (snapshotRaw === null || snapshotRaw === undefined) {
    return { environmentId, status, generation, projects: [], threads: [], error };
  }
  const root = rec(snapshotRaw);
  const projects: ProjectSummaryView[] = [];
  for (const pRaw of arr(root["projects"])) {
    const record = rec(pRaw);
    const id = firstNonEmptyString(record, ["id", "projectId"]);
    if (id.length === 0) continue;
    const title = firstNonEmptyString(record, ["title", "name", "label"]);
    const displayTitle = title.length > 0 ? title : id;
    const mono = projectMonogram(displayTitle);
    projects.push({
      id,
      title: displayTitle,
      workspaceRoot: firstNonEmptyString(record, ["workspaceRoot", "root", "path"]),
      monogramInitial: mono.initial,
      monogramBg: mono.background,
      monogramFg: mono.foreground,
    });
  }

  const threads: ThreadSummaryView[] = [];
  for (const tRaw of arr(root["threads"])) {
    const record = rec(tRaw);
    const id = firstNonEmptyString(record, ["id", "threadId"]);
    if (id.length === 0) continue;
    const settledAt = isoTime(record["settledAt"]);
    const archivedAt = isoTime(record["archivedAt"]);
    const settled = settledAt.length > 0;
    const archived = record["archived"] === true || archivedAt.length > 0;
    const pendingApprovalCount = num(record["pendingApprovalCount"]);
    const pendingUserInputCount = num(record["pendingUserInputCount"]);
    const hasError = record["hasError"] === true || firstNonEmptyString(record, ["lastError"]).length > 0;

    const rawStatus = firstNonEmptyString(record, ["latestRunStatus", "status", "state", "phase"]);
    let threadStatus = normalizeShellThreadStatus(rawStatus, hasError, settled, archived);
    if (pendingApprovalCount > 0 || record["hasPendingApproval"] === true) {
      threadStatus = "approval";
    } else if (pendingUserInputCount > 0 || record["hasPendingUserInput"] === true) {
      threadStatus = "user_input";
    }

    const title = firstNonEmptyString(record, ["title", "name"]);
    const pinnedAt = isoTime(record["pinnedAt"]);
    const pinned = record["pinned"] === true || pinnedAt.length > 0;
    const updatedAt = isoTime(record["updatedAt"] ?? record["updated"] ?? record["createdAt"]);

    const modelSel = rec(record["modelSelection"]);
    const modelName = extractShortModelName(firstNonEmptyString(modelSel, ["model"]));
    const providerDriver = firstNonEmptyString(modelSel, ["provider"]);

    let prNumber = 0;
    let prState = "";
    let prUrl = "";
    const linkedPr = rec(record["linkedPullRequest"]);
    if (num(linkedPr["number"]) > 0) {
      prNumber = num(linkedPr["number"]);
      prState = firstNonEmptyString(linkedPr, ["state"]);
      prUrl = firstNonEmptyString(linkedPr, ["url"]);
    } else {
      const linkedPrs = arr(record["linkedPullRequests"]);
      if (linkedPrs.length > 0) {
        const firstPr = rec(linkedPrs[0]);
        prNumber = num(firstPr["number"]);
        prState = firstNonEmptyString(firstPr, ["state"]);
        prUrl = firstNonEmptyString(firstPr, ["url"]);
      }
    }

    const lastVisited = isoTime(record["lastVisitedAt"]);
    const completedAt = isoTime(record["latestRunCompletedAt"]);
    const unread =
      record["unread"] === true ||
      record["markedUnread"] === true ||
      (completedAt.length > 0 && lastVisited.length > 0 && completedAt > lastVisited);

    threads.push({
      id,
      title: title.length > 0 ? title : "Untitled",
      projectId: firstNonEmptyString(record, ["projectId", "project"]),
      branch: firstNonEmptyString(record, ["branch"]),
      worktreePath: firstNonEmptyString(record, ["worktreePath"]),
      status: threadStatus,
      updatedAt,
      relativeTime: formatShellRelativeTime(updatedAt),
      pinned,
      unread,
      settled,
      archived,
      modelName,
      providerDriver,
      prNumber,
      prState,
      prUrl,
    });
  }

  return { environmentId, status, generation, projects, threads, error };
}
