/**
 * Reactive state stores bridging the `T3Runtime` facade (v4) to ArkUI V2 (`@ObservedV2` / `@Trace`).
 */

import {
  T3Runtime,
  type CloudAccountView,
  type CloudEnvironmentView,
  type CloudHostRequestView,
  type Disposer,
  type EmailSignInChallengeView,
  type EnvironmentSummary,
  type ModelSelectionInput,
  type OAuthStartResult,
  type PendingRuntimeRequestView,
  type SendMessageOptions,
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

/** T3 Connect Clerk account + cloud environment discovery + machine approval store. */
@ObservedV2
export class CloudStore {
  @Trace account: CloudAccountView | null = null;
  @Trace loaded: boolean = false;
  @Trace busy: boolean = false;
  @Trace pendingOAuth: boolean = false;
  @Trace lastAuthUrl: string = "";
  @Trace cloudEnvironments: CloudEnvironmentView[] = [];
  @Trace hostRequests: CloudHostRequestView[] = [];
  @Trace statusMessage: string = "";
  @Trace errorMessage: string = "";

  private runtime: T3Runtime | null = null;
  private disposeWatch: Disposer | null = null;

  bind(runtime: T3Runtime): void {
    if (this.runtime === runtime && this.disposeWatch !== null) {
      return;
    }
    this.unbind();
    this.runtime = runtime;
    this.disposeWatch = runtime.watchCloudAccount((next: CloudAccountView | null) => {
      this.account = next;
      if (next !== null) {
        this.pendingOAuth = false;
        this.errorMessage = "";
        this.refreshCloud();
      } else {
        this.cloudEnvironments = [];
        this.hostRequests = [];
      }
    });
    runtime
      .initCloudAccount()
      .then((acc: CloudAccountView | null) => {
        this.account = acc;
        this.loaded = true;
        if (acc !== null) {
          this.refreshCloud();
        }
      })
      .catch((error: Error) => {
        this.loaded = true;
        this.errorMessage = error instanceof Error ? error.message : String(error);
      });
  }

  startOAuth(strategy: "oauth_google" | "oauth_github"): void {
    const runtime = this.runtime;
    if (runtime === null || this.busy) {
      return;
    }
    this.busy = true;
    this.errorMessage = "";
    this.statusMessage = strategy === "oauth_google" ? "Opening Google sign-in…" : "Opening GitHub sign-in…";
    runtime
      .startCloudOAuth(strategy)
      .then((res: OAuthStartResult) => {
        this.pendingOAuth = true;
        this.lastAuthUrl = res.authUrl;
        this.statusMessage = `Waiting for browser sign-in (${res.redirectUrl})…`;
      })
      .catch((error: Error) => {
        this.pendingOAuth = false;
        this.statusMessage = "";
        this.errorMessage = error instanceof Error ? error.message : String(error);
      })
      .finally(() => {
        this.busy = false;
      });
  }

  completeOAuth(callbackUrl: string): void {
    const runtime = this.runtime;
    if (runtime === null || callbackUrl.trim().length === 0) {
      return;
    }
    this.busy = true;
    this.errorMessage = "";
    this.statusMessage = "Completing T3 Connect sign-in…";
    runtime
      .completeCloudOAuth(callbackUrl.trim())
      .then((acc: CloudAccountView) => {
        this.account = acc;
        this.pendingOAuth = false;
        this.statusMessage = `Signed in as ${acc.email.length > 0 ? acc.email : acc.userId}`;
        this.refreshCloud();
      })
      .catch((error: Error) => {
        this.statusMessage = "";
        this.errorMessage = error instanceof Error ? error.message : String(error);
      })
      .finally(() => {
        this.busy = false;
      });
  }

  startEmailSignIn(email: string, onChallenge: (challenge: EmailSignInChallengeView) => void): void {
    const runtime = this.runtime;
    if (runtime === null || this.busy) {
      return;
    }
    this.busy = true;
    this.errorMessage = "";
    this.statusMessage = "Sending verification code…";
    runtime
      .startCloudEmailSignIn(email)
      .then((challenge: EmailSignInChallengeView) => {
        if (challenge.completed) {
          this.statusMessage = "Signed in to T3 Connect";
          this.refreshCloud();
        } else {
          this.statusMessage =
            challenge.strategy === "password"
              ? "Enter your password to continue."
              : `6-digit verification code sent to ${email}`;
        }
        onChallenge(challenge);
      })
      .catch((error: Error) => {
        this.statusMessage = "";
        this.errorMessage = error instanceof Error ? error.message : String(error);
      })
      .finally(() => {
        this.busy = false;
      });
  }

  completeEmailSignIn(signInId: string, strategy: string, secret: string, onSuccess: () => void): void {
    const runtime = this.runtime;
    if (runtime === null || this.busy) {
      return;
    }
    this.busy = true;
    this.errorMessage = "";
    this.statusMessage = "Verifying…";
    runtime
      .completeCloudEmailSignIn(signInId, strategy, secret)
      .then((acc: CloudAccountView) => {
        this.account = acc;
        this.statusMessage = `Signed in as ${acc.email.length > 0 ? acc.email : acc.userId}`;
        this.refreshCloud();
        onSuccess();
      })
      .catch((error: Error) => {
        this.statusMessage = "";
        this.errorMessage = error instanceof Error ? error.message : String(error);
      })
      .finally(() => {
        this.busy = false;
      });
  }

  refreshCloud(): void {
    const runtime = this.runtime;
    if (runtime === null || this.account === null) {
      return;
    }
    this.busy = true;
    this.errorMessage = "";
    runtime
      .refreshCloudEnvironments()
      .catch(() => undefined)
      .then(() => runtime.listCloudEnvironments())
      .then((envs: CloudEnvironmentView[]) => {
        this.cloudEnvironments = envs.slice();
      })
      .catch((error: Error) => {
        this.errorMessage = error instanceof Error ? error.message : String(error);
      })
      .finally(() => {
        this.busy = false;
      });

    runtime
      .listCloudHostRequests()
      .then((reqs: CloudHostRequestView[]) => {
        this.hostRequests = reqs.slice();
      })
      .catch(() => undefined);
  }

  connectCloudEnvironment(environmentId: string, label: string): void {
    const runtime = this.runtime;
    if (runtime === null) {
      return;
    }
    this.busy = true;
    this.errorMessage = "";
    this.statusMessage = `Connecting to ${label}…`;
    runtime
      .connectCloudEnvironment(environmentId, label)
      .then(() => {
        this.statusMessage = `Connected ${label}`;
        this.refreshCloud();
      })
      .catch((error: Error) => {
        this.statusMessage = "";
        this.errorMessage = error instanceof Error ? error.message : String(error);
      })
      .finally(() => {
        this.busy = false;
      });
  }

  deregisterCloudEnvironment(environmentId: string): void {
    const runtime = this.runtime;
    if (runtime === null) {
      return;
    }
    this.busy = true;
    this.errorMessage = "";
    runtime
      .deregisterCloudEnvironment(environmentId)
      .then(() => {
        this.statusMessage = "Server deregistered from T3 Connect";
        this.refreshCloud();
      })
      .catch((error: Error) => {
        this.errorMessage = error instanceof Error ? error.message : String(error);
      })
      .finally(() => {
        this.busy = false;
      });
  }

  decideHostRequest(requestId: string, approve: boolean, hostKeyThumbprint: string): void {
    const runtime = this.runtime;
    if (runtime === null) {
      return;
    }
    this.busy = true;
    this.errorMessage = "";
    runtime
      .decideCloudHostRequest(requestId, approve, hostKeyThumbprint)
      .then(() => {
        this.statusMessage = approve ? "Machine approved" : "Machine rejected";
        this.refreshCloud();
      })
      .catch((error: Error) => {
        this.errorMessage = error instanceof Error ? error.message : String(error);
      })
      .finally(() => {
        this.busy = false;
      });
  }

  signOut(): void {
    const runtime = this.runtime;
    if (runtime === null) {
      return;
    }
    this.busy = true;
    this.errorMessage = "";
    runtime
      .signOutCloud()
      .then(() => {
        this.account = null;
        this.cloudEnvironments = [];
        this.hostRequests = [];
        this.pendingOAuth = false;
        this.statusMessage = "Signed out of T3 Connect";
      })
      .catch((error: Error) => {
        this.errorMessage = error instanceof Error ? error.message : String(error);
      })
      .finally(() => {
        this.busy = false;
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

/** The set of paired & T3 Connect environments (home screen, environment switcher). */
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
    this.refreshOverview();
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

  pinThread(threadId: string, pinned: boolean): void {
    if (this.runtime === null || this.environmentId.length === 0) {
      return;
    }
    this.runtime.pinThread(this.environmentId, threadId, pinned).catch((e: Error) => {
      this.error = e instanceof Error ? e.message : String(e);
    });
  }

  settleThread(threadId: string, settled: boolean): void {
    if (this.runtime === null || this.environmentId.length === 0) {
      return;
    }
    const call = settled
      ? this.runtime.settleThread(this.environmentId, threadId)
      : this.runtime.unsettleThread(this.environmentId, threadId);
    call.catch((e: Error) => {
      this.error = e instanceof Error ? e.message : String(e);
    });
  }

  archiveThread(threadId: string, archived: boolean): void {
    if (this.runtime === null || this.environmentId.length === 0) {
      return;
    }
    const call = archived
      ? this.runtime.archiveThread(this.environmentId, threadId)
      : this.runtime.unarchiveThread(this.environmentId, threadId);
    call.catch((e: Error) => {
      this.error = e instanceof Error ? e.message : String(e);
    });
  }

  renameThread(threadId: string, title: string): void {
    if (this.runtime === null || this.environmentId.length === 0 || title.trim().length === 0) {
      return;
    }
    this.runtime.renameThread(this.environmentId, threadId, title.trim()).catch((e: Error) => {
      this.error = e instanceof Error ? e.message : String(e);
    });
  }

  deleteThread(threadId: string): void {
    if (this.runtime === null || this.environmentId.length === 0) {
      return;
    }
    this.runtime.deleteThread(this.environmentId, threadId).catch((e: Error) => {
      this.error = e instanceof Error ? e.message : String(e);
    });
  }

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

  projectTitleFor(projectId: string): string {
    for (let i = 0; i < this.projects.length; i++) {
      if (this.projects[i].id === projectId) {
        return this.projects[i].title;
      }
    }
    return "";
  }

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
  @Trace activeToolLabel: string = "";
  @Trace pendingRequests: PendingRuntimeRequestView[] = [];
  @Trace error: string | null = null;
  @Trace revision: number = 0;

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
      this.activeToolLabel = next.activeToolLabel;
      this.pendingRequests = next.pendingRequests.slice();
      this.revision += 1;
    });
    runtime.visitThread(environmentId, threadId).catch(() => undefined);
  }

  send(text: string, options?: SendMessageOptions): void {
    const runtime = this.runtime;
    if (runtime === null || text.trim().length === 0) {
      return;
    }
    this.error = null;
    const effectiveOptions: SendMessageOptions = options ?? {
      runtimeMode: this.view !== null ? this.view.runtimeMode : "full-access",
      interactionMode: this.view !== null ? this.view.interactionMode : "default",
    };
    runtime.sendMessage(this.environmentId, this.threadId, text, effectiveOptions).catch((error: Error) => {
      this.error = error instanceof Error ? error.message : String(error);
    });
  }

  approvePlan(planId: string): void {
    const runtime = this.runtime;
    if (runtime === null || planId.length === 0) {
      return;
    }
    this.error = null;
    const mode = this.view !== null ? this.view.runtimeMode : "full-access";
    runtime.approvePlan(this.environmentId, this.threadId, planId, mode).catch((error: Error) => {
      this.error = error instanceof Error ? error.message : String(error);
    });
  }

  setModel(selection: ModelSelectionInput): void {
    const runtime = this.runtime;
    if (runtime === null) {
      return;
    }
    this.error = null;
    runtime.setThreadModel(this.environmentId, this.threadId, selection).catch((error: Error) => {
      this.error = error instanceof Error ? error.message : String(error);
    });
  }

  setRuntimeMode(runtimeMode: string): void {
    const runtime = this.runtime;
    if (runtime === null) {
      return;
    }
    this.error = null;
    runtime.setThreadRuntimeMode(this.environmentId, this.threadId, runtimeMode).catch((error: Error) => {
      this.error = error instanceof Error ? error.message : String(error);
    });
  }

  setInteractionMode(interactionMode: string): void {
    const runtime = this.runtime;
    if (runtime === null) {
      return;
    }
    this.error = null;
    runtime.setThreadInteractionMode(this.environmentId, this.threadId, interactionMode).catch((error: Error) => {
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

  respondUserInput(requestId: string, answers: Object): void {
    const runtime = this.runtime;
    if (runtime === null || requestId.length === 0) {
      return;
    }
    this.error = null;
    runtime
      .respondToUserInput(this.environmentId, {
        threadId: this.threadId,
        requestId,
        answers,
      })
      .catch((error: Error) => {
        this.error = error instanceof Error ? error.message : String(error);
      });
  }

  copyText(text: string): void {
    if (this.runtime === null || text.length === 0) {
      return;
    }
    this.runtime.copyToClipboard(text).catch(() => undefined);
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
    this.activeToolLabel = "";
    this.pendingRequests = [];
    this.error = null;
  }
}
