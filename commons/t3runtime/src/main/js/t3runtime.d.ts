/**
 * Type declarations for the bundled HarmonyOS T3 Code client runtime (`t3runtime.js`).
 * Kept in lockstep with `runtime/src/entry.ts`, `runtime/src/runtime.ts`, `runtime/src/projectors.ts`,
 * `runtime/src/ohosClerk.ts`, and `runtime/src/ohosThemes.ts`.
 */

export type NativeLogLevel = "debug" | "info" | "warn" | "error";
export type NativeNetworkStatus = "online" | "offline" | "unknown";
export type NativeNetworkKind = "wifi" | "cellular" | "ethernet" | "other";
export type NativeAppState = "active" | "background";
export type NativeHeader = readonly [string, string];

export interface NativeNetworkPath {
  readonly status: NativeNetworkStatus;
  readonly kind: NativeNetworkKind;
}

export interface NativeHttpRequest {
  readonly url: string;
  readonly method: string;
  readonly headers: readonly NativeHeader[];
  readonly body?: string;
  readonly bodyBase64?: string;
}

export interface NativeHttpResponse {
  readonly status: number;
  readonly headers: readonly NativeHeader[];
  readonly bodyText: string;
  readonly bodyBase64?: string;
}

export interface NativeSubscription {
  remove(): void;
}

export interface NativeSocketBridge {
  send(data: string | ArrayBuffer): Promise<void>;
  close(code?: number, reason?: string): void;
  addOnOpenedListener(listener: () => void): NativeSubscription;
  addOnMessageReceivedListener(listener: (data: string | ArrayBuffer) => void): NativeSubscription;
  addOnClosedListener(listener: (code: number, reason: string) => void): NativeSubscription;
  addOnErrorListener(listener: (message: string) => void): NativeSubscription;
}

export interface NativeDeviceInfo {
  readonly label: string;
  readonly deviceType: "mobile" | "tablet" | "desktop";
  readonly os: string;
  readonly osVersion: string;
  readonly surface: "mobile" | "desktop";
  readonly appVersion: string;
}

export interface NativeUrlProviders {
  readonly URL: Object;
  readonly URLSearchParams: Object;
}

export interface NativeHost {
  log(level: NativeLogLevel, message: string): void;
  request(request: NativeHttpRequest): Promise<NativeHttpResponse>;
  uploadLocalFile?(url: string, localPath: string, mimeType: string, sizeBytes: number): Promise<number>;
  openWebSocket(url: string, headers: readonly NativeHeader[]): NativeSocketBridge;
  currentNetworkPath(): NativeNetworkPath;
  onNetworkPathChange(listener: (path: NativeNetworkPath) => void): NativeSubscription;
  currentAppState(): NativeAppState;
  onAppStateChange(listener: (state: NativeAppState) => void): NativeSubscription;
  monotonicNowMs(): number;
  getSecureItem(key: string): Promise<string | undefined>;
  setSecureItem(key: string, value: string): Promise<void>;
  removeSecureItem(key: string): Promise<void>;
  readCacheFile(relativePath: string): Promise<string | undefined>;
  writeCacheFile(relativePath: string, contents: string): Promise<void>;
  removeCacheFiles(relativePath: string): Promise<void>;
  cacheFilesSize(relativeDirectory: string): Promise<number>;
  randomBytes(length: number): Uint8Array;
  digest(algorithm: string, data: Uint8Array): Uint8Array;
  readonly url: NativeUrlProviders;
  deviceInfo(): NativeDeviceInfo;
  openExternalUrl?(url: string): Promise<void>;
  copyToClipboard?(text: string): Promise<void>;
}

// ---- T3 Connect / Cloud Account ----

export interface CloudAccountView {
  readonly userId: string;
  readonly email: string;
  readonly name: string;
  readonly imageUrl: string;
}

export interface EmailSignInChallengeView {
  readonly signInId: string;
  readonly strategy: "email_code" | "password" | "complete";
  readonly completed: boolean;
}

export interface OAuthStartResult {
  readonly authUrl: string;
  readonly redirectUrl: string;
}

export interface CloudEnvironmentView {
  readonly environmentId: string;
  readonly label: string;
  readonly availability: "checking" | "online" | "offline" | "error";
  readonly connected: boolean;
  readonly providerKind: string;
  readonly linkedAt: string;
  readonly error: string;
}

export interface CloudHostRequestView {
  readonly requestId: string;
  readonly label: string;
  readonly hostKeyThumbprint: string;
  readonly status: string;
  readonly createdAt: string;
}

// ---- Facade view-models ----

export interface EnvironmentSummary {
  readonly environmentId: string;
  readonly label: string;
  readonly enabled: boolean;
  readonly phase: string;
  readonly errorDetail: string;
  readonly isCloud: boolean;
}

export interface PairingInput {
  readonly pairingUrl?: string;
  readonly host?: string;
  readonly pairingCode?: string;
}

export interface ShellSnapshot {
  readonly environmentId: string;
  readonly status: string;
  readonly generation: number;
  readonly snapshotJson: string | null;
  readonly error: string | null;
}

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

export interface ThreadSnapshot {
  readonly threadId: string;
  readonly snapshotJson: string;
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

export interface AssetImageRequest {
  readonly kind: "attachment" | "markdown";
  readonly urlOrPath: string;
  readonly attachmentId?: string;
  readonly fileName?: string;
  readonly mimeType?: string;
  readonly threadId?: string;
  readonly cwd?: string;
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

  readonly removeAgentCreditsOnMerge: boolean;
  readonly defaultAutoPull: boolean;
  readonly ghqCloneLayout: boolean;
  readonly pullRequestMergeMethod: "" | "merge" | "squash" | "rebase";
  readonly reviewGuidesEnabled: boolean;
  readonly sourceControlWritingStyleMode: string;
  readonly sourceControlFollowTemplates: boolean;

  readonly newWorktreesStartFromOrigin: boolean;
  readonly worktreeSubmodules: "" | "recursive" | "top-level" | "none";
  readonly branchNamingMode: "static" | "semantic" | "custom";
  readonly branchNamePrefix: string;
  readonly branchNameInstructions: string;
  readonly worktreesDirectory: string;

  readonly enableProviderUpdateChecks: boolean;
  readonly continueThreadsAfterServerUpdate: boolean;
  readonly keepAwakeWhileAgentsWork: boolean;
  readonly requireConnectDeviceApproval: boolean;
  readonly enablePreviewTunnel: boolean;

  readonly threadGroupsEnabled: boolean;
  readonly fastWorktreeCheckout: boolean;
  readonly backgroundCompactionEnabled: boolean;
  readonly workflowsEnabled: boolean;
  readonly agentFeedbackMode: "off" | "on-request" | "auto";
  readonly idleCompaction: string;

  readonly mcpGatewayEnabled: boolean;
  readonly mcpServers: readonly McpServerView[];
  readonly disabledSkills: readonly string[];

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

export interface CreateScheduledTaskInput {
  readonly title: string;
  readonly prompt: string;
  readonly projectId: string;
  readonly intervalMinutes?: number;
  readonly dailyTime?: string;
  readonly threadMode?: "new_thread" | "continue" | "fresh_session";
}

export interface ProjectUpdateInput {
  readonly title?: string;
  readonly pinned?: boolean;
  readonly archived?: boolean;
}

export interface CreateThreadOptions {
  readonly projectId: string;
  readonly title?: string;
  readonly providerInstanceId?: string;
  readonly model?: string;
  readonly effort?: string;
  readonly branch?: string;
  readonly worktreePath?: string;
  readonly runtimeMode?: "approval-required" | "auto-accept-edits" | "auto" | "full-access";
  readonly interactionMode?: "default" | "plan";
}

export interface ModelSelectionInput {
  readonly provider: string;
  readonly providerInstanceId?: string;
  readonly model: string;
  readonly effort?: string;
  readonly effortOptionId?: string;
}

export interface SendMessageOptions {
  readonly attachments?: readonly Object[];
  readonly modelSelection?: Object;
  readonly runtimeMode?: string;
  readonly interactionMode?: string;
  readonly dispatchMode?: string;
  readonly context?: Object;
}

export interface LocalAttachmentUploadRequest {
  readonly localPath: string;
  readonly kind: "image" | "file";
  readonly name: string;
  readonly mimeType: string;
  readonly sizeBytes: number;
}

export interface UploadedAttachmentRef {
  readonly type: "image" | "file";
  readonly id: string;
  readonly name: string;
  readonly mimeType: string;
  readonly sizeBytes: number;
}

export interface ApprovalInput {
  readonly threadId: string;
  readonly requestId: string;
  readonly decision: string;
  readonly feedback?: string;
}

export interface UserInputResponse {
  readonly threadId: string;
  readonly requestId: string;
  readonly answers: Object;
  readonly attachmentsByQuestionId?: Object;
}

export type EnvironmentsWatcher = (environments: readonly EnvironmentSummary[]) => void;
export type CloudAccountWatcher = (account: CloudAccountView | null) => void;
export type ShellWatcher = (snapshot: ShellSnapshot) => void;
export type ShellViewWatcher = (view: ShellView) => void;
export type ThreadWatcher = (snapshot: ThreadSnapshot) => void;
export type ThreadViewWatcher = (view: ThreadView) => void;
export type TerminalOutputCallback = (chunk: string, reset: boolean) => void;
export type TerminalExitCallback = (exitCode: number | null) => void;
export type WorkflowsWatcher = (runs: readonly WorkflowRunView[]) => void;
export type ScheduledTasksWatcher = (tasks: readonly ScheduledTaskView[]) => void;
export type Disposer = () => void;

export declare class T3Runtime {
  static create(host: NativeHost): T3Runtime;

  // Native utilities
  openExternalUrl(url: string): Promise<void>;
  copyToClipboard(text: string): Promise<void>;

  // T3 Connect (Clerk OAuth + Email + Managed Relay)
  initCloudAccount(): Promise<CloudAccountView | null>;
  getCloudAccount(): CloudAccountView | null;
  watchCloudAccount(callback: CloudAccountWatcher): Disposer;
  startCloudOAuth(
    strategy: "oauth_google" | "oauth_github",
    preferredRedirectUrl?: string,
  ): Promise<OAuthStartResult>;
  completeCloudOAuth(callbackUrl: string): Promise<CloudAccountView>;
  startCloudEmailSignIn(email: string): Promise<EmailSignInChallengeView>;
  completeCloudEmailSignIn(
    signInId: string,
    strategy: string,
    secret: string,
  ): Promise<CloudAccountView>;
  signOutCloud(): Promise<void>;
  refreshCloudEnvironments(): Promise<void>;
  listCloudEnvironments(): Promise<CloudEnvironmentView[]>;
  connectCloudEnvironment(environmentId: string, label: string): Promise<void>;
  deregisterCloudEnvironment(environmentId: string): Promise<void>;
  listCloudHostRequests(): Promise<CloudHostRequestView[]>;
  decideCloudHostRequest(
    requestId: string,
    approve: boolean,
    hostKeyThumbprint?: string,
  ): Promise<void>;

  // Environments
  registerPairing(input: PairingInput): Promise<string>;
  listEnvironments(): Promise<readonly EnvironmentSummary[]>;
  watchEnvironments(callback: EnvironmentsWatcher): Disposer;
  removeEnvironment(environmentId: string): Promise<void>;
  retryEnvironment(environmentId: string): Promise<void>;

  // Shell
  getShell(environmentId: string): Promise<ShellSnapshot>;
  watchShell(environmentId: string, callback: ShellWatcher): Disposer;
  watchShellView(environmentId: string, callback: ShellViewWatcher): Disposer;

  // Thread
  getThreadSnapshot(environmentId: string, threadId: string): Promise<ThreadSnapshot | null>;
  watchThread(environmentId: string, threadId: string, callback: ThreadViewWatcher): Disposer;
  watchThreadSnapshot(environmentId: string, threadId: string, callback: ThreadWatcher): Disposer;

  // Commands
  uploadAttachment(
    environmentId: string,
    attachment: LocalAttachmentUploadRequest,
  ): Promise<UploadedAttachmentRef>;
  deletePendingAttachment(environmentId: string, attachmentId: string): Promise<void>;
  sendMessage(environmentId: string, threadId: string, text: string, options?: SendMessageOptions): Promise<void>;
  approvePlan(environmentId: string, threadId: string, planId: string, runtimeMode?: string): Promise<void>;
  stopThread(environmentId: string, threadId: string, runId?: string): Promise<void>;
  resumeThreadQueue(environmentId: string, threadId: string, runId?: string): Promise<void>;
  promoteQueuedRun(environmentId: string, threadId: string, queuedRunId: string, targetRunId: string): Promise<void>;
  cancelQueuedRun(environmentId: string, threadId: string, runId: string): Promise<void>;
  reorderQueuedRun(environmentId: string, threadId: string, runId: string, beforeRunId: string | null): Promise<void>;
  editQueuedRun(environmentId: string, threadId: string, runId: string, text: string): Promise<void>;
  createThread(environmentId: string, options: CreateThreadOptions): Promise<string>;
  setThreadModel(environmentId: string, threadId: string, selection: ModelSelectionInput): Promise<void>;
  setThreadRuntimeMode(environmentId: string, threadId: string, runtimeMode: string): Promise<void>;
  setThreadInteractionMode(environmentId: string, threadId: string, interactionMode: string): Promise<void>;
  renameThread(environmentId: string, threadId: string, title: string): Promise<void>;
  visitThread(environmentId: string, threadId: string): Promise<void>;
  respondToApproval(environmentId: string, input: ApprovalInput): Promise<void>;
  respondToUserInput(environmentId: string, input: UserInputResponse): Promise<void>;
  dismissUserInput(
    environmentId: string,
    input: { threadId: string; requestId: string },
  ): Promise<void>;
  deleteThread(environmentId: string, threadId: string): Promise<void>;
  pinThread(environmentId: string, threadId: string, pinned: boolean): Promise<void>;
  archiveThread(environmentId: string, threadId: string): Promise<void>;
  unarchiveThread(environmentId: string, threadId: string): Promise<void>;
  settleThread(environmentId: string, threadId: string): Promise<void>;
  unsettleThread(environmentId: string, threadId: string): Promise<void>;

  // Workspace
  getGitStatus(environmentId: string, cwd: string): Promise<GitStatusView>;
  getBranchCommits(environmentId: string, cwd: string): Promise<CommitView[]>;
  getThreadDiff(environmentId: string, threadId: string): Promise<ThreadDiffBundleView>;
  getFileDiff(
    environmentId: string,
    cwd: string,
    filePath: string,
    changeType?: DiffFileKind,
    oldPath?: string,
  ): Promise<FileDiffView>;
  listFiles(environmentId: string, cwd: string, directoryPath?: string): Promise<FileEntryView[]>;
  readFile(environmentId: string, cwd: string, relativePath: string): Promise<FileContentView>;
  gitPull(environmentId: string, cwd: string): Promise<void>;

  // Terminal & Previews
  attachTerminal(
    environmentId: string,
    threadId: string,
    terminalId: string,
    cwd: string,
    cols: number,
    rows: number,
    onOutput: TerminalOutputCallback,
    onExit?: TerminalExitCallback,
  ): Disposer;
  writeTerminal(environmentId: string, threadId: string, terminalId: string, data: string): Promise<void>;
  resizeTerminal(environmentId: string, threadId: string, terminalId: string, cols: number, rows: number): Promise<void>;
  closeTerminal(environmentId: string, threadId: string, terminalId: string): Promise<void>;
  listPreviews(environmentId: string, threadId: string): Promise<PreviewSessionView[]>;

  // Forge, Usage & Assets
  getServerOverview(environmentId: string): Promise<ServerOverviewView>;
  getUsageLimits(environmentId: string, forceRefresh?: boolean): Promise<UsageSummaryView[]>;
  getUsageAnalytics(environmentId: string, days?: number): Promise<UsageAnalyticsView>;
  resolveAssetImageUrl(environmentId: string, req: AssetImageRequest): Promise<string | null>;
  listPullRequests(environmentId: string, state?: "open" | "closed" | "all"): Promise<PullRequestView[]>;
  listIssues(environmentId: string, state?: "open" | "closed" | "all"): Promise<IssueView[]>;
  watchWorkflows(environmentId: string, callback: WorkflowsWatcher): Disposer;

  // Client Preferences, Storage, Diagnostics & Full Server Settings (v5)
  loadClientPreferencesJson(): Promise<string | null>;
  saveClientPreferencesJson(json: string): Promise<void>;
  loadComposerDraftsJson(): Promise<string | null>;
  saveComposerDraftsJson(json: string): Promise<void>;
  getCacheSizeBytes(relativeDir?: string): Promise<number>;
  clearCacheFiles(relativePath?: string): Promise<void>;
  getDiagnosticsReport(): Promise<string>;
  getServerSettings(environmentId: string): Promise<ServerSettingsView>;
  updateServerSettings(environmentId: string, patch: Record<string, Object | null | boolean | number | string>): Promise<ServerSettingsView>;
  refreshServerProviders(environmentId: string): Promise<ServerSettingsView>;
  startProviderAuth(environmentId: string, instanceId: string): Promise<string>;
  logoutProviderAuth(environmentId: string, instanceId: string): Promise<void>;
  updateProject(environmentId: string, projectId: string, input: ProjectUpdateInput): Promise<void>;
  deleteProject(environmentId: string, projectId: string): Promise<void>;
  createProject(environmentId: string, title: string, workspaceRoot: string): Promise<void>;
  watchScheduledTasks(environmentId: string, callback: ScheduledTasksWatcher): Disposer;
  setScheduledTaskEnabled(environmentId: string, taskId: string, enabled: boolean): Promise<void>;
  runScheduledTaskNow(environmentId: string, taskId: string): Promise<void>;
  deleteScheduledTask(environmentId: string, taskId: string): Promise<void>;
  createScheduledTask(environmentId: string, input: CreateScheduledTaskInput): Promise<void>;
  listArchivedThreads(environmentId: string): Promise<ArchivedThreadView[]>;

  dispose(): Promise<void>;
}

export declare function setNativeHost(host: NativeHost): void;
export declare function hasNativeHost(): boolean;
export declare function installGlobals(): void;

// ---- Official Theme Engine ----

export type ThemeAppearance = "light" | "dark";

export interface ThemeColors {
  readonly canvas: string;
  readonly chrome: string;
  readonly surface: string;
  readonly surfaceRaised: string;
  readonly surfaceOverlay: string;
  readonly text: string;
  readonly textMuted: string;
  readonly border: string;
  readonly input: string;
  readonly focus: string;
  readonly accent: string;
  readonly accentForeground: string;
  readonly secondary: string;
  readonly secondaryForeground: string;
  readonly muted: string;
  readonly mutedForeground: string;
  readonly placeholder: string;
  readonly error: string;
  readonly errorForeground: string;
  readonly errorSurface: string;
  readonly warning: string;
  readonly warningForeground: string;
  readonly warningSurface: string;
  readonly accentSurface: string;
  readonly accentSurfaceForeground: string;
  readonly messageSurface: string;
  readonly messageForeground: string;
  readonly codeBackground: string;
  readonly codeForeground: string;
  readonly sidebar: string;
  readonly sidebarForeground: string;
  readonly sidebarMutedForeground: string;
  readonly sidebarRowSelected: string;
  readonly sidebarBorder: string;
  readonly terminalBackground: string;
  readonly terminalForeground: string;
}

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

export declare const OHOS_THEME_OPTIONS: readonly ThemeOptionView[];
export declare function resolveOhosTheme(themeId: string, appearance: ThemeAppearance): OhosThemePalette;
export declare function projectMonogram(title: string): ProjectMonogramView;

export declare const T3_CODE_LIGHT_THEME_COLORS: ThemeColors;
export declare const T3_CODE_DARK_THEME_COLORS: ThemeColors;
export declare const MOBILE_DEFAULT_THEME_ID: string;
export declare const BUILT_IN_THEME_IDS: readonly string[];
