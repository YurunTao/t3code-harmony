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
  type QueuedRunView,
  type SendMessageOptions,
  type ServerOverviewView,
  type ShellView,
  type ThreadView,
  type UploadedAttachmentRef,
} from "../../js/t3runtime.js";
import { attachmentPicker, type DraftAttachmentItem } from "../AttachmentPicker.ets";
import { hapticsManager } from "../HapticsManager.ets";
import { preferencesStore } from "./Preferences.ets";
import { tr } from "./I18n.ets";
import {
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
    this.statusMessage =
      strategy === "oauth_google"
        ? tr("Opening Google sign-in…", "正在打开 Google 登录…")
        : tr("Opening GitHub sign-in…", "正在打开 GitHub 登录…");
    runtime
      .startCloudOAuth(strategy)
      .then((res: OAuthStartResult) => {
        this.pendingOAuth = true;
        this.lastAuthUrl = res.authUrl;
        this.statusMessage = tr(
          `Waiting for browser sign-in (${res.redirectUrl})…`,
          `等待浏览器完成登录 (${res.redirectUrl})…`,
        );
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
    this.statusMessage = tr("Completing T3 Connect sign-in…", "正在完成 T3 Connect 登录…");
    runtime
      .completeCloudOAuth(callbackUrl.trim())
      .then((acc: CloudAccountView) => {
        this.account = acc;
        this.pendingOAuth = false;
        const who = acc.email.length > 0 ? acc.email : acc.userId;
        this.statusMessage = tr(`Signed in as ${who}`, `已登录：${who}`);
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
    this.statusMessage = tr("Sending verification code…", "正在发送验证码…");
    runtime
      .startCloudEmailSignIn(email)
      .then((challenge: EmailSignInChallengeView) => {
        if (challenge.completed) {
          this.statusMessage = tr("Signed in to T3 Connect", "已登录 T3 Connect");
          this.refreshCloud();
        } else {
          this.statusMessage =
            challenge.strategy === "password"
              ? tr("Enter your password to continue.", "请输入密码以继续登录。")
              : tr(`6-digit verification code sent to ${email}`, `6 位验证码已发送至 ${email}`);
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
    this.statusMessage = tr("Verifying…", "正在验证…");
    runtime
      .completeCloudEmailSignIn(signInId, strategy, secret)
      .then((acc: CloudAccountView) => {
        this.account = acc;
        const who = acc.email.length > 0 ? acc.email : acc.userId;
        this.statusMessage = tr(`Signed in as ${who}`, `已登录：${who}`);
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
    this.statusMessage = tr(`Connecting to ${label}…`, `正在连接 ${label}…`);
    runtime
      .connectCloudEnvironment(environmentId, label)
      .then(() => {
        this.statusMessage = tr(`Connected ${label}`, `已添加并连接 ${label}`);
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
        this.statusMessage = tr("Server deregistered from T3 Connect", "已从 T3 Connect 注销该主机");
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
        this.statusMessage = approve ? tr("Machine approved", "已批准该主机") : tr("Machine rejected", "已拒绝该主机");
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
        this.statusMessage = tr("Signed out of T3 Connect", "已退出 T3 Connect 登录");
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
    this.disposeWatch = runtime.watchShellView(environmentId, (view: ShellView) => {
      this.projects = view.projects.slice();
      this.threads = view.threads.slice();
      this.status = view.status;
      this.error = view.error;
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
  @Trace respondingRequestId: string = "";
  @Trace queuedRuns: QueuedRunView[] = [];
  @Trace queueHeld: boolean = false;
  @Trace canSendQueuedNow: boolean = false;
  @Trace canPromoteQueuedToSteer: boolean = false;
  @Trace queueBusyRunId: string = "";
  @Trace uploadingAttachments: boolean = false;
  @Trace error: string | null = null;
  @Trace revision: number = 0;

  private runtime: T3Runtime | null = null;
  private environmentId: string = "";
  private threadId: string = "";
  private disposeWatch: Disposer | null = null;
  private streamHapticSeeded: boolean = false;
  private lastStreamMsgId: string = "";
  private lastStreamMsgLen: number = 0;

  private processStreamHaptics(next: ThreadView): void {
    let latestId = "";
    let latestLen = 0;
    let found = false;
    for (let i = next.items.length - 1; i >= 0; i--) {
      const it = next.items[i];
      if (it.kind === "assistant" && it.streaming) {
        latestId = it.id;
        latestLen = it.text.length;
        found = true;
        break;
      }
    }
    if (!this.streamHapticSeeded) {
      // First snapshot only seeds state so opening a thread mid-stream stays silent.
      this.streamHapticSeeded = true;
      this.lastStreamMsgId = latestId;
      this.lastStreamMsgLen = latestLen;
      return;
    }
    if (!found) {
      this.lastStreamMsgId = "";
      this.lastStreamMsgLen = 0;
      return;
    }
    const idChanged = latestId !== this.lastStreamMsgId;
    const textGrew = latestLen > this.lastStreamMsgLen;
    this.lastStreamMsgId = latestId;
    this.lastStreamMsgLen = latestLen;
    if (preferencesStore.streamingHapticsEnabled && (idChanged || textGrew)) {
      hapticsManager.streamTick();
    }
  }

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
      if (this.respondingRequestId.length > 0) {
        let stillPending = false;
        for (let i = 0; i < this.pendingRequests.length; i++) {
          if (this.pendingRequests[i].requestId === this.respondingRequestId) {
            stillPending = true;
            break;
          }
        }
        if (!stillPending) {
          this.respondingRequestId = "";
        }
      }
      this.queuedRuns = next.queuedRuns !== undefined ? next.queuedRuns.slice() : [];
      this.queueHeld = next.queueHeld === true;
      this.canSendQueuedNow = next.canSendQueuedNow === true;
      this.canPromoteQueuedToSteer = next.canPromoteQueuedToSteer === true;
      this.revision += 1;
      this.processStreamHaptics(next);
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
      dispatchMode: this.isRunning ? preferencesStore.followUpBehavior : undefined,
    };
    runtime.sendMessage(this.environmentId, this.threadId, text, effectiveOptions).catch((error: Error) => {
      this.error = error instanceof Error ? error.message : String(error);
    });
  }

  /** Upload local attachments and send the message. Returns "" on success, or an error string on failure. */
  async sendWithAttachments(text: string, attachments: DraftAttachmentItem[]): Promise<string> {
    const runtime = this.runtime;
    const trimmed = text.trim();
    if (runtime === null) {
      return tr("Not connected to an environment.", "未连接到环境");
    }
    if (trimmed.length === 0 && attachments.length === 0) {
      return "";
    }
    if (attachments.length === 0) {
      this.send(text);
      return "";
    }
    this.error = null;
    this.uploadingAttachments = true;
    const uploadedRefs: UploadedAttachmentRef[] = [];
    try {
      for (let i = 0; i < attachments.length; i++) {
        const item = attachments[i];
        const ref = await runtime.uploadAttachment(this.environmentId, {
          localPath: item.localPath,
          kind: item.kind,
          name: item.name,
          mimeType: item.mimeType,
          sizeBytes: item.sizeBytes,
        });
        uploadedRefs.push(ref);
      }
      const effectiveOptions: SendMessageOptions = {
        runtimeMode: this.view !== null ? this.view.runtimeMode : "full-access",
        interactionMode: this.view !== null ? this.view.interactionMode : "default",
        dispatchMode: this.isRunning ? preferencesStore.followUpBehavior : undefined,
        attachments: uploadedRefs,
      };
      await runtime.sendMessage(this.environmentId, this.threadId, text, effectiveOptions);
      for (let i = 0; i < attachments.length; i++) {
        attachmentPicker.discardFile(attachments[i].localPath);
      }
      return "";
    } catch (error) {
      for (let i = 0; i < uploadedRefs.length; i++) {
        runtime.deletePendingAttachment(this.environmentId, uploadedRefs[i].id).catch(() => undefined);
      }
      const msg = error instanceof Error ? error.message : String(error);
      this.error = msg;
      return msg;
    } finally {
      this.uploadingAttachments = false;
    }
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

  sendQueuedNow(runId: string): void {
    const runtime = this.runtime;
    if (runtime === null || runId.length === 0 || this.queueBusyRunId.length > 0) {
      return;
    }
    this.error = null;
    this.queueBusyRunId = runId;
    const action =
      this.canSendQueuedNow
        ? runtime.resumeThreadQueue(this.environmentId, this.threadId, runId)
        : this.activeRunId.length > 0
          ? runtime.promoteQueuedRun(this.environmentId, this.threadId, runId, this.activeRunId)
          : runtime.resumeThreadQueue(this.environmentId, this.threadId, runId);
    action
      .catch((error: Error) => {
        this.error = error instanceof Error ? error.message : String(error);
      })
      .finally(() => {
        if (this.queueBusyRunId === runId) {
          this.queueBusyRunId = "";
        }
      });
  }

  resumeQueue(): void {
    const runtime = this.runtime;
    if (runtime === null || this.queueBusyRunId.length > 0) {
      return;
    }
    this.error = null;
    this.queueBusyRunId = "__resume__";
    runtime
      .resumeThreadQueue(this.environmentId, this.threadId)
      .catch((error: Error) => {
        this.error = error instanceof Error ? error.message : String(error);
      })
      .finally(() => {
        if (this.queueBusyRunId === "__resume__") {
          this.queueBusyRunId = "";
        }
      });
  }

  removeQueuedRun(runId: string): void {
    const runtime = this.runtime;
    if (runtime === null || runId.length === 0 || this.queueBusyRunId.length > 0) {
      return;
    }
    this.error = null;
    this.queueBusyRunId = runId;
    runtime
      .cancelQueuedRun(this.environmentId, this.threadId, runId)
      .catch((error: Error) => {
        this.error = error instanceof Error ? error.message : String(error);
      })
      .finally(() => {
        if (this.queueBusyRunId === runId) {
          this.queueBusyRunId = "";
        }
      });
  }

  reorderQueuedRun(runId: string, beforeRunId: string | null): void {
    const runtime = this.runtime;
    if (runtime === null || runId.length === 0 || this.queueBusyRunId.length > 0) {
      return;
    }
    this.error = null;
    this.queueBusyRunId = runId;
    runtime
      .reorderQueuedRun(this.environmentId, this.threadId, runId, beforeRunId)
      .catch((error: Error) => {
        this.error = error instanceof Error ? error.message : String(error);
      })
      .finally(() => {
        if (this.queueBusyRunId === runId) {
          this.queueBusyRunId = "";
        }
      });
  }

  editQueuedRun(runId: string, text: string): void {
    const runtime = this.runtime;
    const trimmed = text.trim();
    if (runtime === null || runId.length === 0 || trimmed.length === 0 || this.queueBusyRunId.length > 0) {
      return;
    }
    this.error = null;
    this.queueBusyRunId = runId;
    runtime
      .editQueuedRun(this.environmentId, this.threadId, runId, trimmed)
      .catch((error: Error) => {
        this.error = error instanceof Error ? error.message : String(error);
      })
      .finally(() => {
        if (this.queueBusyRunId === runId) {
          this.queueBusyRunId = "";
        }
      });
  }

  respondApproval(requestId: string, decision: string, feedback?: string): void {
    const runtime = this.runtime;
    if (runtime === null || requestId.length === 0 || this.respondingRequestId === requestId) {
      return;
    }
    this.error = null;
    this.respondingRequestId = requestId;
    runtime
      .respondToApproval(this.environmentId, {
        threadId: this.threadId,
        requestId,
        decision,
        feedback,
      })
      .catch((error: Error) => {
        this.error = error instanceof Error ? error.message : String(error);
      })
      .finally(() => {
        if (this.respondingRequestId === requestId) {
          this.respondingRequestId = "";
        }
      });
  }

  respondUserInput(requestId: string, answers: Object): void {
    const runtime = this.runtime;
    if (runtime === null || requestId.length === 0 || this.respondingRequestId === requestId) {
      return;
    }
    this.error = null;
    this.respondingRequestId = requestId;
    runtime
      .respondToUserInput(this.environmentId, {
        threadId: this.threadId,
        requestId,
        answers,
      })
      .catch((error: Error) => {
        this.error = error instanceof Error ? error.message : String(error);
      })
      .finally(() => {
        if (this.respondingRequestId === requestId) {
          this.respondingRequestId = "";
        }
      });
  }

  dismissUserInput(requestId: string): void {
    const runtime = this.runtime;
    if (runtime === null || requestId.length === 0 || this.respondingRequestId === requestId) {
      return;
    }
    this.error = null;
    this.respondingRequestId = requestId;
    runtime
      .dismissUserInput(this.environmentId, {
        threadId: this.threadId,
        requestId,
      })
      .catch((error: Error) => {
        this.error = error instanceof Error ? error.message : String(error);
      })
      .finally(() => {
        if (this.respondingRequestId === requestId) {
          this.respondingRequestId = "";
        }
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
    this.respondingRequestId = "";
    this.queuedRuns = [];
    this.queueHeld = false;
    this.canSendQueuedNow = false;
    this.canPromoteQueuedToSteer = false;
    this.queueBusyRunId = "";
    this.error = null;
    this.streamHapticSeeded = false;
    this.lastStreamMsgId = "";
    this.lastStreamMsgLen = 0;
  }
}
