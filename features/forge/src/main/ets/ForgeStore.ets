/**
 * Forge store (Phase 4) — wired to real `T3Runtime` Facade v3 RPCs:
 * Pull Requests, Issues, Workflows live subscription, and Provider Usage quotas.
 */

import {
  type Disposer,
  type IssueView,
  type PullRequestView,
  T3Runtime,
  type UsageAnalyticsView,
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
      buckets.push({
        label: b.label,
        used: b.used,
        limit: b.limit,
        unit: b.unit,
        resetsAt: b.resetsAt,
      });
    }
    out.push({ provider: v.provider, model: v.model, buckets });
  }
  return out;
}

export type ForgeTab = "prs" | "issues" | "usage";
export type ForgeUsageSubTab = "limits" | "analytics" | "workflows";

@ObservedV2
export class ForgeStore {
  @Trace pullRequests: PullRequestRow[] = [];
  @Trace issues: IssueRow[] = [];
  @Trace workflows: WorkflowRunRow[] = [];
  @Trace usageList: UsageSummary[] = [];
  @Trace usage: UsageSummary | null = null;
  @Trace analytics: UsageAnalyticsView | null = null;
  @Trace analyticsDays: number = 30;
  @Trace loading: boolean = false;
  @Trace error: string | null = null;

  private runtime: T3Runtime | null = null;
  private environmentId: string = "";
  private disposeWorkflows: Disposer | null = null;
  private activeTab: ForgeTab | null = null;
  private activeUsageSubTab: ForgeUsageSubTab = "limits";
  private loadedPrs: boolean = false;
  private loadedIssues: boolean = false;
  private loadedUsage: boolean = false;
  private loadedAnalyticsDays: number = 0;

  /**
   * Passively register the target environment without issuing any RPCs or opening streams.
   * Data is fetched lazily when the user opens a Forge tab via `activate()`.
   */
  setTarget(runtime: T3Runtime, environmentId: string): void {
    if (environmentId.length === 0) {
      this.unbind();
      return;
    }
    if (this.runtime === runtime && this.environmentId === environmentId) {
      return;
    }
    this.stopWorkflowsWatch();
    this.runtime = runtime;
    this.environmentId = environmentId;
    this.pullRequests = [];
    this.issues = [];
    this.workflows = [];
    this.usageList = [];
    this.usage = null;
    this.analytics = null;
    this.error = null;
    this.loadedPrs = false;
    this.loadedIssues = false;
    this.loadedUsage = false;
    this.loadedAnalyticsDays = 0;
  }

  /** Legacy alias kept passive; callers should use `setTarget()` + `activate()`. */
  bind(runtime: T3Runtime, environmentId: string): void {
    this.setTarget(runtime, environmentId);
  }

  /** Activate a specific Forge tab and fetch only that tab's data (and WS stream if needed). */
  activate(tab: ForgeTab, usageSubTab: ForgeUsageSubTab = "limits", force: boolean = false): void {
    this.activeTab = tab;
    this.activeUsageSubTab = usageSubTab;
    if (this.runtime === null || this.environmentId.length === 0) {
      return;
    }
    if (tab === "prs") {
      this.stopWorkflowsWatch();
      if (force || !this.loadedPrs) {
        this.refreshPullRequests();
      }
    } else if (tab === "issues") {
      this.stopWorkflowsWatch();
      if (force || !this.loadedIssues) {
        this.refreshIssues();
      }
    } else if (usageSubTab === "workflows") {
      this.startWorkflowsWatch();
    } else if (usageSubTab === "analytics") {
      this.stopWorkflowsWatch();
      if (force || this.loadedAnalyticsDays !== this.analyticsDays) {
        this.refreshAnalytics(this.analyticsDays);
      }
    } else {
      this.stopWorkflowsWatch();
      if (force || !this.loadedUsage) {
        this.refreshUsage(force);
      }
    }
  }

  setAnalyticsDays(days: number): void {
    this.analyticsDays = days;
    this.refreshAnalytics(days);
  }

  /** Suspend live streams when leaving Forge tabs or entering background. */
  deactivate(): void {
    this.activeTab = null;
    this.stopWorkflowsWatch();
  }

  private startWorkflowsWatch(): void {
    const runtime = this.runtime;
    const envId = this.environmentId;
    if (runtime === null || envId.length === 0 || this.disposeWorkflows !== null) {
      return;
    }
    this.disposeWorkflows = runtime.watchWorkflows(envId, (runs: readonly WorkflowRunView[]) => {
      if (this.environmentId === envId) {
        this.workflows = toWorkflows(runs);
      }
    });
  }

  private stopWorkflowsWatch(): void {
    if (this.disposeWorkflows !== null) {
      this.disposeWorkflows();
      this.disposeWorkflows = null;
    }
  }

  refreshPullRequests(): void {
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
          this.loadedPrs = true;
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
  }

  refreshIssues(): void {
    const runtime = this.runtime;
    const envId = this.environmentId;
    if (runtime === null || envId.length === 0) {
      return;
    }
    this.loading = true;
    this.error = null;
    runtime
      .listIssues(envId, "open")
      .then((list: IssueView[]) => {
        if (this.environmentId === envId) {
          this.issues = toIssues(list);
          this.loadedIssues = true;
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
  }

  refreshUsage(forceRefresh: boolean = false): void {
    const runtime = this.runtime;
    const envId = this.environmentId;
    if (runtime === null || envId.length === 0) {
      return;
    }
    this.loading = true;
    this.error = null;
    runtime
      .getUsageLimits(envId, forceRefresh)
      .then((list: UsageSummaryView[]) => {
        if (this.environmentId === envId) {
          const summaries = toUsageSummaries(list);
          this.usageList = summaries;
          this.usage = summaries.length > 0 ? summaries[0] : null;
          this.loadedUsage = true;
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
  }

  refreshAnalytics(days: number = this.analyticsDays): void {
    const runtime = this.runtime;
    const envId = this.environmentId;
    if (runtime === null || envId.length === 0) {
      return;
    }
    this.loading = true;
    this.error = null;
    runtime
      .getUsageAnalytics(envId, days)
      .then((view: UsageAnalyticsView) => {
        if (this.environmentId === envId && this.analyticsDays === days) {
          this.analytics = view;
          this.loadedAnalyticsDays = days;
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
  }

  refresh(): void {
    if (this.activeTab !== null) {
      this.activate(this.activeTab, this.activeUsageSubTab, true);
      return;
    }
    this.refreshPullRequests();
  }

  unbind(): void {
    this.stopWorkflowsWatch();
    this.runtime = null;
    this.environmentId = "";
    this.activeTab = null;
    this.pullRequests = [];
    this.issues = [];
    this.workflows = [];
    this.usageList = [];
    this.usage = null;
    this.analytics = null;
    this.loadedPrs = false;
    this.loadedIssues = false;
    this.loadedUsage = false;
    this.loadedAnalyticsDays = 0;
    this.error = null;
  }
}
