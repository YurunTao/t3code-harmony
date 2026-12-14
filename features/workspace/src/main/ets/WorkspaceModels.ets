/**
 * View-models for the workspace features (Git, diff, files, terminal, preview).
 *
 * These mirror the shapes the facade will expose once the Phase 2 data APIs are wired
 * (see WorkspaceStore for the extension points). Kept ArkTS-strict (`Object`, explicit types).
 */

export type DiffKind = "added" | "modified" | "deleted" | "renamed";

export interface DiffFileRow {
  readonly path: string;
  readonly oldPath: string;
  readonly kind: DiffKind;
  readonly additions: number;
  readonly deletions: number;
}

export interface GitStatus {
  readonly branch: string;
  readonly ahead: number;
  readonly behind: number;
  readonly files: DiffFileRow[];
  readonly clean: boolean;
}

export interface CommitRow {
  readonly id: string;
  readonly summary: string;
  readonly author: string;
  readonly timestamp: string;
}

export interface FileNode {
  readonly path: string;
  readonly name: string;
  readonly isDirectory: boolean;
  readonly children: FileNode[];
}

/** One rendered diff line: context / added / deleted / hunk header. */
export type DiffLineKind = "context" | "added" | "deleted" | "hunk";

export interface DiffLine {
  readonly kind: DiffLineKind;
  readonly oldNumber: number;
  readonly newNumber: number;
  readonly text: string;
}

export interface FileDiff {
  readonly path: string;
  readonly lines: DiffLine[];
}

export type PreviewKind = "html" | "localhost" | "mcp-app" | "none";

export interface PreviewTarget {
  readonly kind: PreviewKind;
  readonly url: string;
  readonly title: string;
}
