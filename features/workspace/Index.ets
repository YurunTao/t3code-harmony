/**
 * Public API of the `workspace` feature HAR (Phase 2 + 3): diff review, git, file browser, terminal,
 * preview, and the store that binds them to the facade.
 */

export { WorkspaceStore } from "./src/main/ets/WorkspaceStore.ets";
export type { WorkspaceTab } from "./src/main/ets/WorkspaceStore.ets";
export { GitPanel } from "./src/main/ets/GitPanel.ets";
export { DiffReviewView } from "./src/main/ets/DiffReviewView.ets";
export { FileBrowser } from "./src/main/ets/FileBrowser.ets";
export { TerminalView } from "./src/main/ets/TerminalView.ets";
export { PreviewView } from "./src/main/ets/PreviewView.ets";
export type {
  CommitRow,
  DiffFileRow,
  DiffLine,
  FileDiff,
  FileNode,
  GitStatus,
  PreviewKind,
  PreviewTarget,
} from "./src/main/ets/WorkspaceModels.ets";
