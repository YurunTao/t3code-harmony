/**
 * Forge store (Phase 4) — wired to real `T3Runtime` Facade v3 RPCs:
 * Pull Requests, Issues, Workflows live subscription, and Provider Usage quotas.
 */

import {
  type Disposer,
  type IssueView,
  type PullRequestView,
  type ServerOverviewView,
  T3Runtime,
  type UsageBucketView,
  type UsageSummaryView,
  type WorkflowRunView,
} from "t3runtime";
import type {
  IssueRow,
  PullRequestRow,
  UsageBucket,
  UsageSummary,
  WorkflowRunRow,
} from "./ForgeModels.ets";

function toPullRequests(views: PullRequestView[]): PullRequestRow[] {
  const out: PullRequestRow[] = [];
  for (let i = 0; i < views.length; i++) {
    const v = views[i];
    out.push({
      id: v.id,
      number: v.number,
      title: v.title,
      state: v.state,
      author: v.author,
      branch: v.branch,
      baseBranch: v.baseBranch,
      checksSummary: v.checksSummary,
      updatedAt: v.updatedAt,
    });
  }
  return out;
}

function toIssues(views: IssueView[]): IssueRow[] {
  const out: IssueRow[] = [];
  for (let i = 0; i < views.length; i++) {
    const v = views[i];
    out.push({
      id: v.id,
      number: v.number,
      title: v.title,
      state: v.state,
      author: v.author,
      labels: v.labels.slice(),
      updatedAt: v.updatedAt,
    });
  }
  return out;
}

function toWorkflows(views: readonly WorkflowRunView[]): WorkflowRunRow[] {
  const out: WorkflowRunRow[] = [];
  for (let i = 0; i < views.length; i++) {
    const v = views[i];
    out.push({
      id: v.id,
      name: v.name,
      branch: v.branch,
      status: v.status,
      startedAt: v.startedAt,
      durationMs: v.durationMs,
    });
  }
  return out;
}

function toUsageSummaries(views: UsageSummaryView[]): UsageSummary[] {
  const out: UsageSummary[] = [];
  for (let i = 0; i < views.length; i++) {
    const v = views[i];
    const buckets: UsageBucket[] = [];
    for (let j = 0; j < v.buckets.length; j++) {
      const b: UsageBucketView = v.buckets[j];
      buckets.push({ label: b.label, used: b.used, limit: b.limit, unit: b.unit });
    }
    out.push({ provider: v.provider, model: v.model, buckets });
  }
  return out;
}

@ObservedV2
export class ForgeStore {
  @Trace pullRequests: PullRequestRow[] = [];
  @Trace issues: IssueRow[] = [];
  @Trace workflows: WorkflowRunRow[] = [];
  @Trace usageList: UsageSummary[] = [];
  @Trace usage: UsageSummary | null = null;
  @Trace loading: boolean = false;
  @Trace error: string | null = null;

  private runtime: T3Runtime | null = null;
  private environmentId: string = "";
  private disposeWorkflows: Disposer | null = null;

  bind(runtime: T3Runtime, environmentId: string): void {
    if (environmentId.length === 0) {
      this.unbind();
      return;
    }
    if (this.runtime === runtime && this.environmentId === environmentId && this.disposeWorkflows !== null) {
      return;
    }
    this.unbind();
    this.runtime = runtime;
    this.environmentId = environmentId;
    this.disposeWorkflows = runtime.watchWorkflows(environmentId, (runs: readonly WorkflowRunView[]) => {
      this.workflows = toWorkflows(runs);
    });
    this.refresh();
  }

  refresh(): void {
    const runtime = this.runtime;
    const envId = this.environmentId;
    if (runtime === null || envId.length === 0) {
      return;
    }
    this.loading = true;
    this.error = null;

    runtime
      .listPullRequests(envId, "open")
      .then((list: PullRequestView[]) => {
        if (this.environmentId === envId) {
          this.pullRequests = toPullRequests(list);
        }
      })
      .catch((err: Error) => {
        this.error = err instanceof Error ? err.message : String(err);
      })
      .finally(() => {
        this.loading = false;
      });

    runtime
      .listIssues(envId, "open")
      .then((list: IssueView[]) => {
        if (this.environmentId === envId) {
          this.issues = toIssues(list);
        }
      })
      .catch(() => undefined);

    runtime
      .getServerOverview(envId)
      .then((overview: ServerOverviewView) => {
        if (this.environmentId === envId) {
          const summaries = toUsageSummaries(overview.usage);
          this.usageList = summaries;
          this.usage = summaries.length > 0 ? summaries[0] : null;
        }
      })
      .catch(() => undefined);
  }

  unbind(): void {
    if (this.disposeWorkflows !== null) {
      this.disposeWorkflows();
      this.disposeWorkflows = null;
    }
    this.runtime = null;
    this.environmentId = "";
    this.pullRequests = [];
    this.issues = [];
    this.workflows = [];
    this.usageList = [];
    this.usage = null;
    this.error = null;
  }
}
