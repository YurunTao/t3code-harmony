/**
 * Reactive state stores bridging the `T3Runtime` facade (v3) to ArkUI V2 (`@ObservedV2` / `@Trace`).
 */

import {
  T3Runtime,
  type Disposer,
  type EnvironmentSummary,
  type PendingRuntimeRequestView,
  type ServerOverviewView,
  type ShellSnapshot,
  type ThreadView,
} from "../../js/t3runtime.js";
import {
  parseShell,
  type ParsedShell,
  type ProjectRow,
  type ThreadRow,
} from "./Models.ets";

/** The set of paired environments (home screen, environment switcher). */
@ObservedV2
export class EnvironmentStore {
  @Trace environments: EnvironmentSummary[] = [];
  @Trace selectedId: string = "";
  @Trace error: string | null = null;

  private runtime: T3Runtime | null = null;
  private disposeWatch: Disposer | null = null;
  private onSelectionChange: ((environmentId: string) => void) | null = null;

  bind(runtime: T3Runtime, onSelectionChange?: (environmentId: string) => void): void {
    this.onSelectionChange = onSelectionChange ?? null;
    if (this.runtime === runtime && this.disposeWatch !== null) {
      if (this.selectedId.length > 0 && this.onSelectionChange !== null) {
        this.onSelectionChange(this.selectedId);
      }
      return;
    }
    this.unbind();
    this.runtime = runtime;
    this.onSelectionChange = onSelectionChange ?? null;
    this.disposeWatch = runtime.watchEnvironments((list: readonly EnvironmentSummary[]) => {
      const prevSelected = this.selectedId;
      this.environments = list.slice();
      if (this.selectedId.length === 0 && list.length > 0) {
        this.selectedId = list[0].environmentId;
      } else if (
        this.selectedId.length > 0 &&
        list.length > 0 &&
        !list.some((env: EnvironmentSummary) => env.environmentId === this.selectedId)
      ) {
        this.selectedId = list[0].environmentId;
      } else if (list.length === 0) {
        this.selectedId = "";
      }
      if (this.selectedId !== prevSelected && this.onSelectionChange !== null) {
        this.onSelectionChange(this.selectedId);
      }
    });
  }

  select(environmentId: string): void {
    this.selectedId = environmentId;
  }

  remove(environmentId: string): void {
    const runtime = this.runtime;
    if (runtime === null) {
      return;
    }
    runtime.removeEnvironment(environmentId).catch((error: Error) => {
      this.error = error instanceof Error ? error.message : String(error);
    });
  }

  unbind(): void {
    if (this.disposeWatch !== null) {
      this.disposeWatch();
      this.disposeWatch = null;
    }
    this.runtime = null;
  }
}

/** The projects, thread list, and server overview of one environment. */
@ObservedV2
export class ShellStore {
  @Trace projects: ProjectRow[] = [];
  @Trace threads: ThreadRow[] = [];
  @Trace status: string = "empty";
  @Trace overview: ServerOverviewView | null = null;
  @Trace error: string | null = null;

  private runtime: T3Runtime | null = null;
  private environmentId: string = "";
  private disposeWatch: Disposer | null = null;

  bind(runtime: T3Runtime, environmentId: string): void {
    if (environmentId.length === 0) {
      this.unbind();
      return;
    }
    if (this.runtime === runtime && this.environmentId === environmentId && this.disposeWatch !== null) {
      return;
    }
    this.unbind();
    this.runtime = runtime;
    this.environmentId = environmentId;
    this.disposeWatch = runtime.watchShell(environmentId, (snapshot: ShellSnapshot) => {
      const parsed: ParsedShell = parseShell(snapshot.snapshotJson, snapshot.status, snapshot.generation);
      this.projects = parsed.projects;
      this.threads = parsed.threads;
      this.status = parsed.status;
      this.error = parsed.error;
    });
    runtime
      .getServerOverview(environmentId)
      .then((overview: ServerOverviewView) => {
        if (this.environmentId === environmentId) {
          this.overview = overview;
        }
      })
      .catch(() => {
        // Server may still be connecting; overview will load on next refresh or NewChat open.
      });
  }

  refreshOverview(): void {
    const runtime = this.runtime;
    const envId = this.environmentId;
    if (runtime === null || envId.length === 0) {
      return;
    }
    runtime
      .getServerOverview(envId)
      .then((overview: ServerOverviewView) => {
        if (this.environmentId === envId) {
          this.overview = overview;
        }
      })
      .catch(() => undefined);
  }

  /** Resolves the workspace root for a project, falling back to the server's default cwd. */
  workspaceRootFor(projectId: string): string {
    for (let i = 0; i < this.projects.length; i++) {
      if (this.projects[i].id === projectId && this.projects[i].workspaceRoot.length > 0) {
        return this.projects[i].workspaceRoot;
      }
    }
    if (this.projects.length > 0 && this.projects[0].workspaceRoot.length > 0) {
      return this.projects[0].workspaceRoot;
    }
    return this.overview !== null ? this.overview.cwd : "";
  }

  /** Threads belonging to a project, newest-first by updatedAt. */
  threadsFor(projectId: string): ThreadRow[] {
    return this.threads
      .filter((thread: ThreadRow) => thread.projectId === projectId)
      .sort((a: ThreadRow, b: ThreadRow) => (a.updatedAt < b.updatedAt ? 1 : a.updatedAt > b.updatedAt ? -1 : 0));
  }

  unbind(): void {
    if (this.disposeWatch !== null) {
      this.disposeWatch();
      this.disposeWatch = null;
    }
    this.runtime = null;
    this.environmentId = "";
    this.projects = [];
    this.threads = [];
    this.overview = null;
    this.status = "empty";
  }
}

/** Live incremental WebSocket timeline store for one active thread. */
@ObservedV2
export class ThreadStore {
  @Trace view: ThreadView | null = null;
  @Trace isRunning: boolean = false;
  @Trace activeRunId: string = "";
  @Trace pendingRequests: PendingRuntimeRequestView[] = [];
  @Trace error: string | null = null;

  private runtime: T3Runtime | null = null;
  private environmentId: string = "";
  private threadId: string = "";
  private disposeWatch: Disposer | null = null;

  bind(runtime: T3Runtime, environmentId: string, threadId: string): void {
    if (environmentId.length === 0 || threadId.length === 0) {
      this.unbind();
      return;
    }
    if (
      this.runtime === runtime &&
      this.environmentId === environmentId &&
      this.threadId === threadId &&
      this.disposeWatch !== null
    ) {
      return;
    }
    this.unbind();
    this.runtime = runtime;
    this.environmentId = environmentId;
    this.threadId = threadId;
    this.error = null;
    this.disposeWatch = runtime.watchThread(environmentId, threadId, (next: ThreadView) => {
      this.view = next;
      this.isRunning = next.isRunning;
      this.activeRunId = next.activeRunId;
      this.pendingRequests = next.pendingRequests.slice();
    });
  }

  send(text: string): void {
    const runtime = this.runtime;
    if (runtime === null || text.trim().length === 0) {
      return;
    }
    this.error = null;
    runtime.sendMessage(this.environmentId, this.threadId, text).catch((error: Error) => {
      this.error = error instanceof Error ? error.message : String(error);
    });
  }

  stop(): void {
    const runtime = this.runtime;
    if (runtime === null) {
      return;
    }
    const runId = this.activeRunId.length > 0 ? this.activeRunId : undefined;
    runtime.stopThread(this.environmentId, this.threadId, runId).catch((error: Error) => {
      this.error = error instanceof Error ? error.message : String(error);
    });
  }

  respondApproval(requestId: string, decision: string, feedback?: string): void {
    const runtime = this.runtime;
    if (runtime === null || requestId.length === 0) {
      return;
    }
    this.error = null;
    runtime
      .respondToApproval(this.environmentId, {
        threadId: this.threadId,
        requestId,
        decision,
        feedback,
      })
      .catch((error: Error) => {
        this.error = error instanceof Error ? error.message : String(error);
      });
  }

  unbind(): void {
    if (this.disposeWatch !== null) {
      this.disposeWatch();
      this.disposeWatch = null;
    }
    this.runtime = null;
    this.environmentId = "";
    this.threadId = "";
    this.view = null;
    this.isRunning = false;
    this.activeRunId = "";
    this.pendingRequests = [];
    this.error = null;
  }
}
