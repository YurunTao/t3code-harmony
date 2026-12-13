/**
 * Reactive state stores bridging the `T3Runtime` facade to ArkUI V2 (`@ObservedV2` / `@Trace`).
 *
 * Each store subscribes to a facade watch stream, parses the JSON into view-models (see Models.ets),
 * and reassigns `@Trace` fields so bound components re-render. Components create a store, `bind()` it
 * to the runtime + an id in `aboutToAppear`, and `unbind()` in `aboutToDisappear`.
 */

import {
  type Disposer,
  type ShellSnapshot,
  type ThreadSnapshot,
  T3Runtime,
  type EnvironmentSummary,
} from "../../js/t3runtime.js";
import {
  parseShell,
  parseThread,
  type ParsedShell,
  type ParsedThread,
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

  bind(runtime: T3Runtime): void {
    if (this.runtime === runtime && this.disposeWatch !== null) {
      return;
    }
    this.unbind();
    this.runtime = runtime;
    this.disposeWatch = runtime.watchEnvironments((list) => {
      this.environments = list.slice();
      if (this.selectedId.length === 0 && list.length > 0) {
        this.selectedId = list[0].environmentId;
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
    runtime.removeEnvironment(environmentId).catch((error: unknown) => {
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

/** The projects + thread list of one environment (the session list). */
@ObservedV2
export class ShellStore {
  @Trace projects: ProjectRow[] = [];
  @Trace threads: ThreadRow[] = [];
  @Trace status: string = "empty";
  @Trace error: string | null = null;

  private runtime: T3Runtime | null = null;
  private environmentId: string = "";
  private disposeWatch: Disposer | null = null;

  bind(runtime: T3Runtime, environmentId: string): void {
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
  }

  /** Threads belonging to a project, newest-first by updatedAt. */
  threadsFor(projectId: string): ThreadRow[] {
    return this.threads
      .filter((thread) => thread.projectId === projectId)
      .sort((a, b) => (a.updatedAt < b.updatedAt ? 1 : a.updatedAt > b.updatedAt ? -1 : 0));
  }

  unbind(): void {
    if (this.disposeWatch !== null) {
      this.disposeWatch();
      this.disposeWatch = null;
    }
    this.runtime = null;
    this.environmentId = "";
  }
}

/** The chat timeline of one thread. */
@ObservedV2
export class ThreadStore {
  @Trace thread: ParsedThread | null = null;
  @Trace error: string | null = null;

  private runtime: T3Runtime | null = null;
  private environmentId: string = "";
  private threadId: string = "";
  private disposeWatch: Disposer | null = null;

  bind(runtime: T3Runtime, environmentId: string, threadId: string): void {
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
    this.disposeWatch = runtime.watchThreadSnapshot(environmentId, threadId, (snapshot: ThreadSnapshot) => {
      this.thread = parseThread(snapshot.snapshotJson, threadId);
    });
  }

  send(text: string): void {
    const runtime = this.runtime;
    if (runtime === null || text.trim().length === 0) {
      return;
    }
    runtime.sendMessage(this.environmentId, this.threadId, text).catch((error: unknown) => {
      this.error = error instanceof Error ? error.message : String(error);
    });
  }

  stop(): void {
    const runtime = this.runtime;
    if (runtime === null) {
      return;
    }
    runtime.stopThread(this.environmentId, this.threadId).catch(() => undefined);
  }

  unbind(): void {
    if (this.disposeWatch !== null) {
      this.disposeWatch();
      this.disposeWatch = null;
    }
    this.runtime = null;
    this.threadId = "";
  }
}
