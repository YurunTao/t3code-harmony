/**
 * Bundle entry point. `tools/bundle-client-runtime.mjs` compiles this (and everything it pulls in)
 * into `commons/t3runtime/src/main/js/t3runtime.js` that the ArkTS HAR imports.
 */

export { T3Runtime } from "./runtime.ts";
export { projectThreadView } from "./projectors.ts";
export type {
  ArchivedThreadView,
  AssetImageRequest,
  CloudAccountView,
  CloudAccountWatcher,
  CloudEnvironmentView,
  CloudHostRequestView,
  CommitView,
  CreateScheduledTaskInput,
  CreateThreadOptions,
  DiffFileKind,
  DiffLineKind,
  DiffLineView,
  Disposer,
  EffortChoiceView,
  EmailSignInChallengeView,
  EnvironmentSummary,
  EnvironmentsWatcher,
  FileContentView,
  FileDiffView,
  FileEntryView,
  GitChangedFileView,
  GitStatusView,
  IssueView,
  LocalAttachmentUploadRequest,
  McpServerView,
  MessageAttachmentView,
  ModelSelectionInput,
  OAuthStartResult,
  PairingInput,
  PendingApprovalOptionView,
  PendingQuestionOptionView,
  PendingRuntimeRequestView,
  PendingUserQuestionView,
  PreviewSessionView,
  ProjectSummaryView,
  ProjectUpdateInput,
  ProviderInfoView,
  ProviderModelView,
  PullRequestView,
  QueuedRunView,
  ScheduledTaskView,
  ScheduledTasksWatcher,
  SendMessageOptions,
  ServerOverviewView,
  ServerProviderStatusView,
  ServerSettingsView,
  ShellSnapshot,
  ShellView,
  ShellViewWatcher,
  ShellWatcher,
  TerminalExitCallback,
  TerminalOutputCallback,
  ThreadDiffBundleView,
  ThreadItemKind,
  ThreadSnapshot,
  ThreadStatusView,
  ThreadSummaryView,
  ThreadTimelineItem,
  ThreadView,
  ThreadViewWatcher,
  ThreadWatcher,
  ToolCallDetailView,
  ToolCategoryIcon,
  UploadedAttachmentRef,
  UsageAnalyticsView,
  UsageBucketView,
  UsageModelBreakdownView,
  UsageProviderBreakdownView,
  UsageSummaryView,
  WorkflowRunView,
  WorkflowsWatcher,
} from "./runtime.ts";

export { setNativeHost, hasNativeHost } from "./nativeHost.ts";
export type {
  NativeAppState,
  NativeDeviceInfo,
  NativeHeader,
  NativeHost,
  NativeHttpRequest,
  NativeHttpResponse,
  NativeLogLevel,
  NativeNetworkKind,
  NativeNetworkPath,
  NativeNetworkStatus,
  NativeSocketBridge,
  NativeSubscription,
} from "./nativeHost.ts";

export {
  OHOS_THEME_OPTIONS,
  projectMonogram,
  resolveOhosTheme,
} from "./ohosThemes.ts";
export type {
  OhosThemePalette,
  ProjectMonogramView,
  ThemeOptionView,
} from "./ohosThemes.ts";

export {
  T3_CODE_LIGHT_THEME_COLORS,
  T3_CODE_DARK_THEME_COLORS,
  MOBILE_DEFAULT_THEME_ID,
  BUILT_IN_THEME_IDS,
  getThemeColorsForAppearance,
} from "@t3tools/shared/themePalettes";
export type {
  ThemeAppearance,
  ThemeColorRole,
  ThemeColors,
  ThemeDefinition,
} from "@t3tools/shared/themePalettes";

export { installGlobals } from "./globals.ts";
