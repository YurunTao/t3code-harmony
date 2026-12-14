/**
 * Public API of the `t3runtime` HAR.
 */

export { T3RuntimeClient } from "./src/main/ets/T3RuntimeClient.ets";
export { HarmonyNativeHost } from "./src/main/ets/HarmonyNativeHost.ets";
export { AppStateManager } from "./src/main/ets/AppStateManager.ets";

// Reactive state stores + view-models.
export { CloudStore, EnvironmentStore, ShellStore, ThreadStore } from "./src/main/ets/store/Stores.ets";
export { themeStore, ThemeStore } from "./src/main/ets/store/Theme.ets";
export type {
  ColorSchemePreference,
  OhosThemePalette,
  TextSizePreset,
  ThemeAppearance,
  ThemeColors,
  ThemeOptionView,
} from "./src/main/ets/store/Theme.ets";
export {
  formatRelativeTime,
  parseShell,
  parseThread,
} from "./src/main/ets/store/Models.ets";
export type {
  ParsedShell,
  ParsedThread,
  ProjectRow,
  ThreadItem,
  ThreadRow,
  ThreadStatus,
} from "./src/main/ets/store/Models.ets";

// Facade + native-host + Phase 1-4 & T3 Connect view-model types.
export { OHOS_THEME_OPTIONS, projectMonogram, resolveOhosTheme, T3Runtime } from "./src/main/js/t3runtime.js";
export type {
  ApprovalInput,
  CloudAccountView,
  CloudAccountWatcher,
  CloudEnvironmentView,
  CloudHostRequestView,
  CommitView,
  CreateThreadOptions,
  DiffFileKind,
  DiffLineKind,
  DiffLineView,
  Disposer,
  EmailSignInChallengeView,
  EnvironmentSummary,
  EnvironmentsWatcher,
  FileContentView,
  FileDiffView,
  FileEntryView,
  GitChangedFileView,
  GitStatusView,
  IssueView,
  ModelSelectionInput,
  NativeDeviceInfo,
  NativeHost,
  NativeUrlProviders,
  OAuthStartResult,
  PairingInput,
  PendingApprovalOptionView,
  PendingQuestionOptionView,
  PendingRuntimeRequestView,
  PendingUserQuestionView,
  PreviewSessionView,
  ProjectMonogramView,
  ProviderInfoView,
  ProviderModelView,
  PullRequestView,
  SendMessageOptions,
  ServerOverviewView,
  ShellSnapshot,
  ShellWatcher,
  TerminalExitCallback,
  TerminalOutputCallback,
  ThreadDiffBundleView,
  ThreadItemKind,
  ThreadSnapshot,
  ThreadTimelineItem,
  ThreadView,
  ThreadViewWatcher,
  ThreadWatcher,
  ToolCallDetailView,
  ToolCategoryIcon,
  UsageBucketView,
  UsageSummaryView,
  UserInputResponse,
  WorkflowRunView,
  WorkflowsWatcher,
} from "./src/main/js/t3runtime.js";
