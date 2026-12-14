/**
 * Workspace state store (Phase 2 + 3) — wired to real `T3Runtime` Facade v3 RPCs:
 * Git status, branch commits, file diffs, remote file tree & reader, PTY terminal stream, previews.
 */

import {
  type CommitView,
  type Disposer,
  type FileContentView,
  type FileDiffView,
  type FileEntryView,
  type GitChangedFileView,
  type GitStatusView,
  type PreviewSessionView,
  type ThreadDiffBundleView,
  T3Runtime,
} from "t3runtime";
import type {
  CommitRow,
  DiffFileRow,
  DiffLine,
  FileDiff,
  FileNode,
  GitStatus,
  PreviewTarget,
} from "./WorkspaceModels.ets";

const EMPTY_GIT_STATUS: GitStatus = { branch: "", ahead: 0, behind: 0, files: [], clean: true };
const MAX_TERMINAL_CHARS = 32_000;
const DEFAULT_TERMINAL_ID = "term-1";

function toGitStatus(view: GitStatusView): GitStatus {
  const files: DiffFileRow[] = [];
  for (let i = 0; i < view.files.length; i++) {
    const f: GitChangedFileView = view.files[i];
    files.push({
      path: f.path,
      oldPath: f.oldPath,
      kind: f.kind,
      additions: f.additions,
      deletions: f.deletions,
    });
  }
  return {
    branch: view.branch,
    ahead: view.ahead,
    behind: view.behind,
    files,
    clean: view.clean,
  };
}

function toCommits(views: CommitView[]): CommitRow[] {
  const out: CommitRow[] = [];
  for (let i = 0; i < views.length; i++) {
    out.push({
      id: views[i].id,
      summary: views[i].summary,
      author: views[i].author,
      timestamp: views[i].timestamp,
    });
  }
  return out;
}

function toFileDiff(view: FileDiffView): FileDiff {
  const lines: DiffLine[] = [];
  for (let i = 0; i < view.lines.length; i++) {
    lines.push({
      kind: view.lines[i].kind,
      oldNumber: view.lines[i].oldNumber,
      newNumber: view.lines[i].newNumber,
      text: view.lines[i].text,
    });
  }
  return { path: view.path, lines };
}

function toFileNodes(entries: FileEntryView[]): FileNode[] {
  const out: FileNode[] = [];
  for (let i = 0; i < entries.length; i++) {
    out.push({
      path: entries[i].path,
      name: entries[i].name,
      isDirectory: entries[i].isDirectory,
      children: [],
    });
  }
  return out;
}

export type WorkspaceTab = "git" | "diff" | "files" | "terminal" | "preview";

@ObservedV2
export class WorkspaceStore {
  @Trace gitStatus: GitStatus = EMPTY_GIT_STATUS;
  @Trace commits: CommitRow[] = [];
  @Trace fileTree: FileNode[] = [];
  @Trace currentDirectory: string = "";
  @Trace selectedFileContent: FileContentView | null = null;
  @Trace selectedDiff: FileDiff | null = null;
  @Trace threadDiffs: FileDiff[] = [];
  @Trace previews: PreviewSessionView[] = [];
  @Trace preview: PreviewTarget = { kind: "none", url: "", title: "" };
  @Trace terminalOutput: string = "";
  @Trace terminalConnected: boolean = false;
  @Trace loading: boolean = false;
  @Trace error: string | null = null;

  private runtime: T3Runtime | null = null;
  private environmentId: string = "";
  private threadId: string = "";
  private cwd: string = "";
  private disposeTerminal: Disposer | null = null;
  private loadedTabs: Set<string> = new Set<string>();

  /**
   * Bind workspace target passively by default so switching threads while the inspector is closed
   * triggers zero RPCs. Pass `activeTab` when the inspector pane is actually visible.
   */
  bind(
    runtime: T3Runtime,
    environmentId: string,
    threadId: string,
    cwd: string = "",
    activeTab?: WorkspaceTab,
  ): void {
    const sameTarget =
      this.runtime === runtime &&
      this.environmentId === environmentId &&
      this.threadId === threadId &&
      this.cwd === cwd;
    if (sameTarget) {
      if (activeTab !== undefined) {
        this.refreshTab(activeTab, false);
      }
      return;
    }
    this.detachTerminal();
    this.runtime = runtime;
    this.environmentId = environmentId;
    this.threadId = threadId;
    this.cwd = cwd;
    this.currentDirectory = "";
    this.gitStatus = EMPTY_GIT_STATUS;
    this.commits = [];
    this.fileTree = [];
    this.selectedDiff = null;
    this.threadDiffs = [];
    this.selectedFileContent = null;
    this.previews = [];
    this.preview = { kind: "none", url: "", title: "" };
    this.loadedTabs.clear();
    this.error = null;
    if (activeTab !== undefined) {
      this.refreshTab(activeTab, true);
    }
  }

  /** Fetch only the RPC(s) required for the currently visible inspector tab. */
  refreshTab(tab: WorkspaceTab, force: boolean = false): void {
    const runtime = this.runtime;
    const envId = this.environmentId;
    if (runtime === null || envId.length === 0) {
      return;
    }
    if (!force && this.loadedTabs.has(tab)) {
      return;
    }
    if (tab === "git") {
      this.fetchGitTab();
    } else if (tab === "diff") {
      this.fetchDiffTab();
    } else if (tab === "files") {
      if (this.cwd.length > 0) {
        this.loadedTabs.add("files");
        this.loadDirectory(this.currentDirectory);
      }
    } else if (tab === "preview") {
      this.fetchPreviewTab();
    }
  }

  private fetchGitTab(): void {
    const runtime = this.runtime;
    const envId = this.environmentId;
    const cwd = this.cwd;
    if (runtime === null || envId.length === 0 || cwd.length === 0) {
      return;
    }
    this.loadedTabs.add("git");
    this.loading = true;
    runtime
      .getGitStatus(envId, cwd)
      .then((status: GitStatusView) => {
        if (this.environmentId === envId && this.cwd === cwd) {
          this.gitStatus = toGitStatus(status);
        }
      })
      .catch((err: Error) => {
        if (this.environmentId === envId) {
          this.error = err instanceof Error ? err.message : String(err);
        }
      })
      .finally(() => {
        if (this.environmentId === envId) {
          this.loading = false;
        }
      });

    runtime
      .getBranchCommits(envId, cwd)
      .then((list: CommitView[]) => {
        if (this.environmentId === envId && this.cwd === cwd) {
          this.commits = toCommits(list);
        }
      })
      .catch(() => undefined);
  }

  private fetchDiffTab(): void {
    const runtime = this.runtime;
    const envId = this.environmentId;
    const tid = this.threadId;
    if (runtime === null || envId.length === 0 || tid.length === 0) {
      return;
    }
    this.loadedTabs.add("diff");
    runtime
      .getThreadDiff(envId, tid)
      .then((bundle: ThreadDiffBundleView) => {
        if (this.environmentId === envId && this.threadId === tid) {
          const converted: FileDiff[] = [];
          for (let i = 0; i < bundle.diffs.length; i++) {
            converted.push(toFileDiff(bundle.diffs[i]));
          }
          this.threadDiffs = converted;
          if (this.selectedDiff === null && converted.length > 0) {
            this.selectedDiff = converted[0];
          }
          if (this.gitStatus.files.length === 0 && bundle.files.length > 0) {
            const rows: DiffFileRow[] = [];
            for (let i = 0; i < bundle.files.length; i++) {
              rows.push({
                path: bundle.files[i].path,
                oldPath: bundle.files[i].oldPath,
                kind: bundle.files[i].kind,
                additions: bundle.files[i].additions,
                deletions: bundle.files[i].deletions,
              });
            }
            this.gitStatus = {
              branch: this.gitStatus.branch,
              ahead: this.gitStatus.ahead,
              behind: this.gitStatus.behind,
              files: rows,
              clean: false,
            };
          }
        }
      })
      .catch(() => undefined);
  }

  private fetchPreviewTab(): void {
    const runtime = this.runtime;
    const envId = this.environmentId;
    const tid = this.threadId;
    if (runtime === null || envId.length === 0 || tid.length === 0) {
      return;
    }
    this.loadedTabs.add("preview");
    runtime
      .listPreviews(envId, tid)
      .then((sessions: PreviewSessionView[]) => {
        if (this.environmentId === envId && this.threadId === tid) {
          this.previews = sessions.slice();
          if (sessions.length > 0 && this.preview.url.length === 0) {
            this.preview = {
              kind: sessions[0].kind === "localhost" ? "localhost" : "html",
              url: sessions[0].url,
              title: sessions[0].title,
            };
          }
        }
      })
      .catch(() => undefined);
  }

  refresh(tab?: WorkspaceTab): void {
    if (tab !== undefined) {
      this.refreshTab(tab, true);
      return;
    }
    this.fetchGitTab();
    if (this.loadedTabs.has("diff")) {
      this.fetchDiffTab();
    }
    if (this.loadedTabs.has("files") && this.cwd.length > 0) {
      this.loadDirectory(this.currentDirectory);
    }
    if (this.loadedTabs.has("preview")) {
      this.fetchPreviewTab();
    }
  }

  pull(): void {
    const runtime = this.runtime;
    if (runtime === null || this.environmentId.length === 0 || this.cwd.length === 0) {
      return;
    }
    this.loading = true;
    runtime
      .gitPull(this.environmentId, this.cwd)
      .then(() => {
        this.refresh();
      })
      .catch((err: Error) => {
        this.error = err instanceof Error ? err.message : String(err);
        this.loading = false;
      });
  }

  openDiffByPath(path: string): void {
    for (let i = 0; i < this.threadDiffs.length; i++) {
      if (this.threadDiffs[i].path === path) {
        this.selectedDiff = this.threadDiffs[i];
        return;
      }
    }
    for (let i = 0; i < this.gitStatus.files.length; i++) {
      if (this.gitStatus.files[i].path === path) {
        this.openDiff(this.gitStatus.files[i]);
        return;
      }
    }
    this.openDiff({ path, oldPath: path, kind: "modified", additions: 0, deletions: 0 });
  }

  selectThreadDiff(path: string): void {
    for (let i = 0; i < this.threadDiffs.length; i++) {
      if (this.threadDiffs[i].path === path) {
        this.selectedDiff = this.threadDiffs[i];
        return;
      }
    }
  }

  openDiff(file: DiffFileRow): void {
    const runtime = this.runtime;
    if (runtime === null || this.environmentId.length === 0 || this.cwd.length === 0) {
      return;
    }
    const envId = this.environmentId;
    runtime
      .getFileDiff(envId, this.cwd, file.path, file.kind, file.oldPath.length > 0 ? file.oldPath : undefined)
      .then((diff: FileDiffView) => {
        if (this.environmentId === envId) {
          this.selectedDiff = toFileDiff(diff);
        }
      })
      .catch((err: Error) => {
        this.error = err instanceof Error ? err.message : String(err);
      });
  }

  loadDirectory(directoryPath: string): void {
    const runtime = this.runtime;
    if (runtime === null || this.environmentId.length === 0 || this.cwd.length === 0) {
      return;
    }
    const envId = this.environmentId;
    this.currentDirectory = directoryPath;
    this.selectedFileContent = null;
    runtime
      .listFiles(envId, this.cwd, directoryPath.length > 0 ? directoryPath : undefined)
      .then((entries: FileEntryView[]) => {
        if (this.environmentId === envId) {
          this.fileTree = toFileNodes(entries);
        }
      })
      .catch((err: Error) => {
        this.error = err instanceof Error ? err.message : String(err);
      });
  }

  openFile(relativePath: string): void {
    const runtime = this.runtime;
    if (runtime === null || this.environmentId.length === 0 || this.cwd.length === 0) {
      return;
    }
    const envId = this.environmentId;
    runtime
      .readFile(envId, this.cwd, relativePath)
      .then((content: FileContentView) => {
        if (this.environmentId === envId) {
          this.selectedFileContent = content;
        }
      })
      .catch((err: Error) => {
        this.error = err instanceof Error ? err.message : String(err);
      });
  }

  closeFile(): void {
    this.selectedFileContent = null;
  }

  connectTerminal(cols: number = 80, rows: number = 24): void {
    const runtime = this.runtime;
    if (runtime === null || this.environmentId.length === 0 || this.threadId.length === 0 || this.cwd.length === 0) {
      return;
    }
    if (this.disposeTerminal !== null) {
      return;
    }
    this.terminalConnected = true;
    this.disposeTerminal = runtime.attachTerminal(
      this.environmentId,
      this.threadId,
      DEFAULT_TERMINAL_ID,
      this.cwd,
      cols,
      rows,
      (chunk: string, reset: boolean) => {
        const next = reset ? chunk : this.terminalOutput + chunk;
        this.terminalOutput =
          next.length > MAX_TERMINAL_CHARS ? next.slice(next.length - MAX_TERMINAL_CHARS) : next;
      },
      () => {
        this.terminalConnected = false;
      },
    );
  }

  sendTerminalInput(data: string): void {
    const runtime = this.runtime;
    if (runtime === null || this.environmentId.length === 0 || this.threadId.length === 0) {
      return;
    }
    runtime.writeTerminal(this.environmentId, this.threadId, DEFAULT_TERMINAL_ID, data).catch((err: Error) => {
      this.error = err instanceof Error ? err.message : String(err);
    });
  }

  clearTerminalBuffer(): void {
    this.terminalOutput = "";
  }

  detachTerminal(): void {
    if (this.disposeTerminal !== null) {
      this.disposeTerminal();
      this.disposeTerminal = null;
    }
    this.terminalConnected = false;
  }

  openPreview(target: PreviewTarget): void {
    this.preview = target;
  }

  unbind(): void {
    this.detachTerminal();
    this.runtime = null;
    this.environmentId = "";
    this.threadId = "";
    this.cwd = "";
    this.gitStatus = EMPTY_GIT_STATUS;
    this.commits = [];
    this.fileTree = [];
    this.selectedDiff = null;
    this.threadDiffs = [];
    this.selectedFileContent = null;
    this.previews = [];
    this.preview = { kind: "none", url: "", title: "" };
    this.terminalOutput = "";
    this.loadedTabs.clear();
    this.error = null;
  }

  get isBound(): boolean {
    return this.runtime !== null;
  }
}
