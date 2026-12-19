/**
 * Public API of the `t3runtime` HAR.
 */

export { T3RuntimeClient } from "./src/main/ets/T3RuntimeClient.ets";
export { HarmonyNativeHost } from "./src/main/ets/HarmonyNativeHost.ets";
export { AppStateManager } from "./src/main/ets/AppStateManager.ets";
export { hapticsManager, HapticsManager } from "./src/main/ets/HapticsManager.ets";
export { voiceInputManager, VoiceInputManager } from "./src/main/ets/VoiceInputManager.ets";
export {
  attachmentPicker,
  AttachmentPicker,
  formatAttachmentFileSize,
} from "./src/main/ets/AttachmentPicker.ets";
export type { DraftAttachmentItem } from "./src/main/ets/AttachmentPicker.ets";

// Reactive state stores + view-models.
export { CloudStore, EnvironmentStore, ShellStore, ThreadStore } from "./src/main/ets/store/Stores.ets";
export { ServerSettingsStore } from "./src/main/ets/store/ServerSettingsStore.ets";
export {
  activeLanguage,
  formatDisplayTimestamp,
  localizeApprovalOption,
  localizeEffortChoice,
  localizeEnvPhase,
  localizeForgeState,
  localizeHostRequestStatus,
  localizePlanStatus,
  localizeRelativeTime,
  localizeThemeLabel,
  localizeToolSummary,
  localizeUsageBucketLabel,
  tr,
} from "./src/main/ets/store/I18n.ets";
export type { ResolvedLang } from "./src/main/ets/store/I18n.ets";
export { DEFAULT_NAV_TAB_ORDER, preferencesStore, PreferencesStore } from "./src/main/ets/store/Preferences.ets";
export { composerDraftStore, ComposerDraftStore } from "./src/main/ets/store/DraftStore.ets";
export type {
  ChatWidthPref,
  ComposerEnterBehaviorPref,
  DiffColorSchemePref,
  DiffLayoutPref,
  EffortDisplayPref,
  FollowUpBehaviorPref,
  MonoFontId,
  NavTabId,
  NotificationModePref,
  ProjectGroupingMode,
  ReadAloudModePref,
  TimestampFormatPref,
  ToolCallVisibilityPref,
  UiFontId,
} from "./src/main/ets/store/Preferences.ets";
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
  UserInputResponse,
  WorkflowRunView,
  WorkflowsWatcher,
} from "./src/main/js/t3runtime.js";
