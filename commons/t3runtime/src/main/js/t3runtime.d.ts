/**
 * Strict ArkTS-safe type declarations for `t3runtime.js` (Facade v3).
 * Keep in sync with `runtime/src/entry.ts` + `runtime/src/runtime.ts` + `runtime/src/projectors.ts`.
 */

// ---- Native host contract ----

export type NativeLogLevel = "debug" | "info" | "warn" | "error";
export type NativeNetworkStatus = "online" | "offline" | "unknown";
export type NativeNetworkKind = "wifi" | "cellular" | "ethernet" | "other";

export interface NativeNetworkPath {
  readonly status: NativeNetworkStatus;
  readonly kind: NativeNetworkKind;
}

export type NativeAppState = "active" | "background";
export type NativeHeader = readonly [name: string, value: string];

export interface NativeHttpRequest {
  readonly url: string;
  readonly method: string;
  readonly headers: readonly NativeHeader[];
  readonly body?: string;
  readonly bodyBase64?: string;
  readonly signal?: Object;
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
}

// ---- Runtime facade view-models ----

export interface EnvironmentSummary {
  readonly environmentId: string;
  readonly label: string;
  readonly enabled: boolean;
  readonly phase: string;
  readonly errorDetail: string;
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

export interface ThreadSnapshot {
  readonly threadId: string;
  readonly snapshotJson: string;
}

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

export interface CreateThreadOptions {
  readonly projectId: string;
  readonly title?: string;
  readonly providerInstanceId?: string;
  readonly model?: string;
  readonly branch?: string;
  readonly worktreePath?: string;
  readonly runtimeMode?: "full-access" | "approval-required";
  readonly interactionMode?: "default" | "plan";
}

export interface SendMessageOptions {
  readonly attachments?: readonly Object[];
  readonly modelSelection?: Object;
  readonly runtimeMode?: string;
  readonly interactionMode?: string;
  readonly dispatchMode?: string;
  readonly context?: Object;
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

export interface ApprovalResponseInput {
  readonly threadId: string;
  readonly requestId: string;
  readonly decision: string;
  readonly feedback?: string;
}

export interface UserInputResponseInput {
  readonly threadId: string;
  readonly requestId: string;
  readonly answers: Record<string, Object>;
}

export type EnvironmentsWatcher = (environments: readonly EnvironmentSummary[]) => void;
export type ShellWatcher = (snapshot: ShellSnapshot) => void;
export type ThreadWatcher = (snapshot: ThreadSnapshot) => void;
export type ThreadViewWatcher = (view: ThreadView) => void;
export type TerminalOutputCallback = (chunk: string, reset: boolean) => void;
export type TerminalExitCallback = (exitCode: number | null) => void;
export type WorkflowsWatcher = (runs: readonly WorkflowRunView[]) => void;
export type Disposer = () => void;

export declare class T3Runtime {
  static create(host: NativeHost): T3Runtime;

  // environments
  registerPairing(input: PairingInput): Promise<string>;
  listEnvironments(): Promise<readonly EnvironmentSummary[]>;
  watchEnvironments(callback: EnvironmentsWatcher): Disposer;
  removeEnvironment(environmentId: string): Promise<void>;
  retryEnvironment(environmentId: string): Promise<void>;

  // shell
  getShell(environmentId: string): Promise<ShellSnapshot>;
  watchShell(environmentId: string, callback: ShellWatcher): Disposer;

  // live streaming thread timeline
  getThreadSnapshot(environmentId: string, threadId: string): Promise<ThreadSnapshot | null>;
  watchThread(environmentId: string, threadId: string, callback: ThreadViewWatcher): Disposer;
  watchThreadSnapshot(environmentId: string, threadId: string, callback: ThreadWatcher): Disposer;

  // commands
  sendMessage(environmentId: string, threadId: string, text: string, options?: SendMessageOptions): Promise<void>;
  stopThread(environmentId: string, threadId: string, runId?: string): Promise<void>;
  createThread(environmentId: string, options: CreateThreadOptions): Promise<string>;
  respondToApproval(environmentId: string, input: ApprovalResponseInput): Promise<void>;
  respondToUserInput(environmentId: string, input: UserInputResponseInput): Promise<void>;
  deleteThread(environmentId: string, threadId: string): Promise<void>;
  pinThread(environmentId: string, threadId: string, pinned: boolean): Promise<void>;
  archiveThread(environmentId: string, threadId: string): Promise<void>;
  settleThread(environmentId: string, threadId: string): Promise<void>;

  // Phase 2: Workspace (Git / Diff / Files)
  getGitStatus(environmentId: string, cwd: string): Promise<GitStatusView>;
  getBranchCommits(environmentId: string, cwd: string): Promise<CommitView[]>;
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

  // Phase 3: Terminal PTY & Previews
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
  resizeTerminal(
    environmentId: string,
    threadId: string,
    terminalId: string,
    cols: number,
    rows: number,
  ): Promise<void>;
  closeTerminal(environmentId: string, threadId: string, terminalId: string): Promise<void>;
  listPreviews(environmentId: string, threadId: string): Promise<PreviewSessionView[]>;

  // Phase 4: Forge (PRs / Issues / Workflows / Server Overview & Usage)
  getServerOverview(environmentId: string): Promise<ServerOverviewView>;
  listPullRequests(environmentId: string, state?: "open" | "closed" | "all"): Promise<PullRequestView[]>;
  listIssues(environmentId: string, state?: "open" | "closed" | "all"): Promise<IssueView[]>;
  watchWorkflows(environmentId: string, callback: WorkflowsWatcher): Disposer;

  dispose(): Promise<void>;
}

export declare function setNativeHost(host: NativeHost): void;
export declare function hasNativeHost(): boolean;
export declare function installGlobals(): void;

// ---- Design tokens ----

export type ThemeAppearance = "light" | "dark";
export type ThemeColorRole = string;
export type ThemeColors = Readonly<Record<ThemeColorRole, string>>;

export type ThemeDefinition = Readonly<{
  id: string;
  label: string;
  appearance: ThemeAppearance;
  colors: ThemeColors;
  variants?: Readonly<Partial<Record<ThemeAppearance, ThemeColors>>>;
  sidebarArtwork?: boolean;
}>;

export declare const T3_CODE_LIGHT_THEME_COLORS: ThemeColors;
export declare const T3_CODE_DARK_THEME_COLORS: ThemeColors;
export declare const MOBILE_DEFAULT_THEME_ID: string;
export declare const BUILT_IN_THEME_IDS: readonly string[];
export declare function getThemeColorsForAppearance(
  theme: ThemeDefinition,
  appearance: ThemeAppearance,
): ThemeColors | null;
