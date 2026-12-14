/**
 * Workspace state store (Git / diff / files / terminal / preview).
 *
 * Holds the `@Trace` view-models the workspace screens render and tracks which environment/thread it
 * is bound to. The data-fetching methods are the Phase 2 facade extension points: they intentionally
 * do NOT call `T3Runtime` methods that do not exist yet, so this module compiles against the current
 * facade. Wiring real data means adding the corresponding APIs to `runtime/src/runtime.ts`
 * (gitStatus / fileTree / fileDiff / previews …) and calling them here — see the TODO markers.
 */

import type { T3Runtime } from "t3runtime";
import type {
  CommitRow,
  DiffFileRow,
  FileDiff,
  FileNode,
  GitStatus,
  PreviewTarget,
} from "./WorkspaceModels.ets";

const EMPTY_GIT_STATUS: GitStatus = { branch: "", ahead: 0, behind: 0, files: [], clean: true };

@ObservedV2
export class WorkspaceStore {
  @Trace gitStatus: GitStatus = EMPTY_GIT_STATUS;
  @Trace commits: CommitRow[] = [];
  @Trace fileTree: FileNode[] = [];
  @Trace selectedDiff: FileDiff | null = null;
  @Trace preview: PreviewTarget = { kind: "none", url: "", title: "" };
  @Trace error: string | null = null;

  private runtime: T3Runtime | null = null;
  private environmentId: string = "";
  private threadId: string = "";

  bind(runtime: T3Runtime, environmentId: string, threadId: string): void {
    this.runtime = runtime;
    this.environmentId = environmentId;
    this.threadId = threadId;
    // TODO(phase-2): call the facade's git/diff/file APIs here once they exist, e.g.
    //   runtime.watchGitStatus(environmentId, (s) => { this.gitStatus = s; });
    //   runtime.watchFileTree(environmentId, threadId, (t) => { this.fileTree = t; });
  }

  unbind(): void {
    this.runtime = null;
    this.environmentId = "";
    this.threadId = "";
    this.selectedDiff = null;
    this.preview = { kind: "none", url: "", title: "" };
  }

  /** TODO(phase-2): fetch the diff for a changed file via the facade; until then, no-op. */
  openDiff(_file: DiffFileRow): void {
    // runtime.openFileDiff(this.environmentId, file.path) -> FileDiff
  }

  /** TODO(phase-3): open a terminal session for the thread via the facade. */
  openTerminal(): void {
    // runtime.openTerminal(this.environmentId, this.threadId)
  }

  /** TODO(phase-3): open a preview target (html render / localhost tunnel / mcp app). */
  openPreview(target: PreviewTarget): void {
    this.preview = target;
  }

  get isBound(): boolean {
    return this.runtime !== null;
  }
}
