/**
 * Forge store: holds pull request / issue / workflow / usage view models for the screens.
 *
 * Like WorkspaceStore, the data-fetching methods are Phase 4 facade extension points — they intentionally
 * do not call `T3Runtime` methods that do not exist yet, so this module compiles against the current
 * facade. Wiring real data means adding forge APIs (listPullRequests / listIssues / listWorkflowRuns /
 * getUsage) to `runtime/src/runtime.ts` and calling them here.
 */

import type { T3Runtime } from "t3runtime";
import type { IssueRow, PullRequestRow, UsageSummary, WorkflowRunRow } from "./ForgeModels.ets";

@ObservedV2
export class ForgeStore {
  @Trace pullRequests: PullRequestRow[] = [];
  @Trace issues: IssueRow[] = [];
  @Trace workflows: WorkflowRunRow[] = [];
  @Trace usage: UsageSummary | null = null;
  @Trace error: string | null = null;

  private runtime: T3Runtime | null = null;
  private environmentId: string = "";

  bind(runtime: T3Runtime, environmentId: string): void {
    this.runtime = runtime;
    this.environmentId = environmentId;
    // TODO(phase-4): runtime.watchPullRequests(environmentId, (rows) => { this.pullRequests = rows; });
    // TODO(phase-4): runtime.watchIssues(environmentId, (rows) => { this.issues = rows; });
    // TODO(phase-4): runtime.watchWorkflowRuns(environmentId, (rows) => { this.workflows = rows; });
    // TODO(phase-4): runtime.watchUsage(environmentId, (summary) => { this.usage = summary; });
  }

  unbind(): void {
    this.runtime = null;
    this.environmentId = "";
  }
}
