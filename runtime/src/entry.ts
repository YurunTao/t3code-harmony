/**
 * Bundle entry point. `tools/bundle-client-runtime.mjs` compiles this (and everything it pulls in)
 * into `commons/t3runtime/src/main/js/t3runtime.js` that the ArkTS HAR imports.
 */

export { T3Runtime } from "./runtime.ts";
export type {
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
