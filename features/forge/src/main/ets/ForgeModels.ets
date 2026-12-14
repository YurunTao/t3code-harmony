/**
 * View models for the forge features (pull requests, issues, workflows, usage). These mirror the shapes
 * the facade will expose once the Phase 4 forge APIs are wired (documented extension points in
 * ForgeStore); keeping them local lets the screens build and render independently.
 */

export type PullRequestState = "open" | "draft" | "merged" | "closed";
export type CheckStatus = "queued" | "inProgress" | "passed" | "failed" | "skipped";

export interface PullRequestRow {
  readonly id: string;
  readonly number: number;
  readonly title: string;
  readonly state: PullRequestState;
  readonly author: string;
  readonly branch: string;
  readonly baseBranch: string;
  readonly checksSummary: string;
  readonly updatedAt: string;
}

export interface CheckRow {
  readonly name: string;
  readonly status: CheckStatus;
  readonly durationMs: number;
}

export interface IssueRow {
  readonly id: string;
  readonly number: number;
  readonly title: string;
  readonly state: "open" | "closed";
  readonly author: string;
  readonly labels: string[];
  readonly updatedAt: string;
}

export type WorkflowStatus = "queued" | "running" | "success" | "failure" | "cancelled";

export interface WorkflowRunRow {
  readonly id: string;
  readonly name: string;
  readonly branch: string;
  readonly status: WorkflowStatus;
  readonly startedAt: string;
  readonly durationMs: number;
}

export interface UsageBucket {
  readonly label: string;
  readonly used: number;
  readonly limit: number;
  readonly unit: string;
  readonly resetsAt: string;
}

export interface UsageSummary {
  readonly provider: string;
  readonly model: string;
  readonly buckets: UsageBucket[];
}
