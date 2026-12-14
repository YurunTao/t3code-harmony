/**
 * Public API of the `t3runtime` HAR.
 */

export { T3RuntimeClient } from "./src/main/ets/T3RuntimeClient.ets";
export { HarmonyNativeHost } from "./src/main/ets/HarmonyNativeHost.ets";
export { AppStateManager } from "./src/main/ets/AppStateManager.ets";

// Reactive state stores + view-models.
export { EnvironmentStore, ShellStore, ThreadStore } from "./src/main/ets/store/Stores.ets";
export { themeStore, ThemeStore } from "./src/main/ets/store/Theme.ets";
export type { ColorSchemePreference, ThemeAppearance, ThemeColors } from "./src/main/ets/store/Theme.ets";
export {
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

// Facade + native-host + Phase 1-4 view-model types.
export { T3Runtime } from "./src/main/js/t3runtime.js";
export type {
  ApprovalResponseInput,
  CommitView,
  CreateThreadOptions,
  DiffFileKind,
  DiffLineKind,
  DiffLineView,
  Disposer,
  EnvironmentSummary,
  EnvironmentsWatcher,
  FileContentView,
  FileDiffView,
  FileEntryView,
  GitChangedFileView,
  GitStatusView,
  IssueView,
  NativeDeviceInfo,
  NativeHost,
  NativeUrlProviders,
  PairingInput,
  PendingRuntimeRequestView,
  PreviewSessionView,
  ProviderInfoView,
  ProviderModelView,
  PullRequestView,
  SendMessageOptions,
  ServerOverviewView,
  ShellSnapshot,
  ShellWatcher,
  TerminalExitCallback,
  TerminalOutputCallback,
  ThreadItemKind,
  ThreadSnapshot,
  ThreadTimelineItem,
  ThreadView,
  ThreadViewWatcher,
  ThreadWatcher,
  UsageBucketView,
  UsageSummaryView,
  UserInputResponseInput,
  WorkflowRunView,
  WorkflowsWatcher,
} from "./src/main/js/t3runtime.js";
