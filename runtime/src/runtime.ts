/**
 * The HarmonyOS runtime facade (v4) — the single boundary the ArkTS layer talks to.
 *
 * Covers the complete official T3 Code remote-client surface over `@t3tools/client-runtime`:
 *  - T3 Connect (Clerk Google/GitHub/Email OAuth, `t3-relay` JWT, cloud machine discovery, connect, host requests, deregister)
 *  - Local Pairing & Environments (direct pairing, live connection phase, retry/remove)
 *  - Shell (live projects + threads SubscriptionRef)
 *  - Thread timeline (real incremental WS `subscribeThread`, thinking blocks, grouped tool calls, proposed plans, approvals + user questions)
 *  - Commands (`createThread`, `sendMessage` with model/mode/effort, `stopThread`, `setThreadModel`, `setThreadRuntimeMode`, `setThreadInteractionMode`, `approvePlan`, pin/settle/unsettle/archive/unarchive/rename/delete/visit)
 *  - Workspace (Git status, commits, working-tree diff, `getFullThreadDiff`, file browser, file read, pull)
 *  - Terminal & Preview (`terminalAttach` PTY stream, write/resize/close, `previewList`)
 *  - Forge (Pull Requests, Issues, Workflows live subscription, Server overview & Usage)
 *  - Native Utilities (`openExternalUrl`, `copyToClipboard`)
 */

import {
  ConnectionOnboarding,
  EnvironmentRegistry,
  EnvironmentSupervisor,
  RelayConnectionRegistration,
  RelayConnectionTarget,
} from "@t3tools/client-runtime/connection";
import * as operations from "@t3tools/client-runtime/operations";
import { Discovery, ManagedRelay } from "@t3tools/client-runtime/relay";
import {
  getInitialServerConfig,
  request,
  subscribe,
} from "@t3tools/client-runtime/rpc";
import { makeEnvironmentShellState, type EnvironmentShellState } from "@t3tools/client-runtime/state/shell";
import {
  applyThreadStreamItem,
  initialThreadStreamState,
  type ThreadStreamState,
} from "@t3tools/client-runtime/state/thread-stream";
import { BoundedThreadSnapshotLoader } from "@t3tools/client-runtime/state/threads";
import {
  MessageId,
  ORCHESTRATION_V2_WS_METHODS,
  ThreadId,
  WS_METHODS,
  type OrchestrationV2ThreadStreamItem,
} from "@t3tools/contracts";
import * as Effect from "effect/Effect";
import * as Exit from "effect/Exit";
import * as Fiber from "effect/Fiber";
import { ManagedRuntime } from "effect";
import * as Option from "effect/Option";
import * as Scope from "effect/Scope";
import * as Stream from "effect/Stream";
import * as SubscriptionRef from "effect/SubscriptionRef";
import { installGlobals } from "./globals.ts";
import { getNativeHost, setNativeHost, type NativeHost } from "./nativeHost.ts";
import {
  CLERK_RELAY_JWT_TEMPLATE,
  ohosClerk,
  type CloudAccountView,
  type EmailSignInChallengeView,
  type OAuthStartResult,
} from "./ohosClerk.ts";
import { layerConnection } from "./ohosHostLayer.ts";
import {
  buildLineDiff,
  parseUnifiedDiff,
  projectArchivedThreads,
  projectCommits,
  projectFileEntries,
  projectGitStatus,
  projectIssues,
  projectPreviews,
  projectPullRequests,
  projectScheduledTasks,
  projectServerOverview,
  projectServerSettings,
  projectShellView,
  projectThreadView,
  projectUsageAnalytics,
  projectWorkflows,
  type ArchivedThreadView,
  type CommitView,
  type FileContentView,
  type FileDiffView,
  type FileEntryView,
  type GitStatusView,
  type IssueView,
  type McpServerView,
  type MessageAttachmentView,
  type PreviewSessionView,
  type ProjectSummaryView,
  type PullRequestView,
  type ScheduledTaskView,
  type ServerOverviewView,
  type ServerProviderStatusView,
  type ServerSettingsView,
  type ShellView,
  type ThreadDiffBundleView,
  type ThreadStatusView,
  type ThreadSummaryView,
  type ThreadView,
  type UsageAnalyticsView,
  type UsageModelBreakdownView,
  type UsageProviderBreakdownView,
  type UsageSummaryView,
  type WorkflowRunView,
} from "./projectors.ts";

export type {
  CloudAccountView,
  EmailSignInChallengeView,
  OAuthStartResult,
} from "./ohosClerk.ts";

export type {
  ArchivedThreadView,
  CommitView,
  DiffFileKind,
  DiffLineKind,
  DiffLineView,
  EffortChoiceView,
  FileContentView,
  FileDiffView,
  FileEntryView,
  GitChangedFileView,
  GitStatusView,
  IssueView,
  McpServerView,
  MessageAttachmentView,
  PendingApprovalOptionView,
  PendingQuestionOptionView,
  PendingRuntimeRequestView,
  PendingUserQuestionView,
  PreviewSessionView,
  ProjectSummaryView,
  ProviderInfoView,
  ProviderModelView,
  PullRequestView,
  QueuedRunView,
  ScheduledTaskView,
  ServerOverviewView,
  ServerProviderStatusView,
  ServerSettingsView,
  ShellView,
  ThreadDiffBundleView,
  ThreadItemKind,
  ThreadStatusView,
  ThreadSummaryView,
  ThreadTimelineItem,
  ThreadView,
  ToolCallDetailView,
  ToolCategoryIcon,
  UsageAnalyticsView,
  UsageBucketView,
  UsageModelBreakdownView,
  UsageProviderBreakdownView,
  UsageSummaryView,
  WorkflowRunView,
} from "./projectors.ts";

export interface AssetImageRequest {
  readonly kind: "attachment" | "markdown";
  readonly urlOrPath: string;
  readonly attachmentId?: string;
  readonly fileName?: string;
  readonly mimeType?: string;
  readonly threadId?: string;
  readonly cwd?: string;
}

// ---- Plain result shapes handed to ArkUI ----

export interface EnvironmentSummary {
  readonly environmentId: string;
  readonly label: string;
  readonly enabled: boolean;
  readonly phase: string;
  readonly errorDetail: string;
  readonly isCloud: boolean;
}

export interface CloudEnvironmentView {
  readonly environmentId: string;
  readonly label: string;
  readonly availability: "checking" | "online" | "offline" | "error";
  readonly connected: boolean;
  readonly providerKind: string;
  readonly linkedAt: string;
  readonly error: string;
}

export interface CloudHostRequestView {
  readonly requestId: string;
  readonly label: string;
  readonly hostKeyThumbprint: string;
  readonly status: string;
  readonly createdAt: string;
}

export interface PairingInput {
  readonly pairingUrl?: string;
  readonly host?: string;
  readonly pairingCode?: string;
}

export interface ShellSnapshot {
  readonly environmentId: string;
  readonly status: string;
  readonly generation: number;
  readonly snapshotJson: string | null;
  readonly error: string | null;
}

export interface ThreadSnapshot {
  readonly threadId: string;
  readonly snapshotJson: string;
}

export interface CreateThreadOptions {
  readonly projectId: string;
  readonly title?: string;
  readonly providerInstanceId?: string;
  readonly model?: string;
  readonly effort?: string;
  readonly branch?: string;
  readonly worktreePath?: string;
  readonly runtimeMode?: "approval-required" | "auto-accept-edits" | "auto" | "full-access";
  readonly interactionMode?: "default" | "plan";
}

export interface ModelSelectionInput {
  readonly provider: string;
  readonly providerInstanceId?: string;
  readonly model: string;
  readonly effort?: string;
  readonly effortOptionId?: string;
}

export interface SendMessageOptions {
  readonly attachments?: readonly unknown[];
  readonly modelSelection?: unknown;
  readonly runtimeMode?: string;
  readonly interactionMode?: string;
  readonly dispatchMode?: string;
  readonly context?: unknown;
}

export interface LocalAttachmentUploadRequest {
  readonly localPath: string;
  readonly kind: "image" | "file";
  readonly name: string;
  readonly mimeType: string;
  readonly sizeBytes: number;
}

export interface UploadedAttachmentRef {
  readonly type: "image" | "file";
  readonly id: string;
  readonly name: string;
  readonly mimeType: string;
  readonly sizeBytes: number;
}

export type EnvironmentsWatcher = (environments: readonly EnvironmentSummary[]) => void;
export type CloudAccountWatcher = (account: CloudAccountView | null) => void;
export type ShellWatcher = (snapshot: ShellSnapshot) => void;
export type ShellViewWatcher = (view: ShellView) => void;
export type ThreadWatcher = (snapshot: ThreadSnapshot) => void;
export type ThreadViewWatcher = (view: ThreadView) => void;
export type TerminalOutputCallback = (chunk: string, reset: boolean) => void;
export type TerminalExitCallback = (exitCode: number | null) => void;
export type WorkflowsWatcher = (runs: readonly WorkflowRunView[]) => void;
export type ScheduledTasksWatcher = (tasks: readonly ScheduledTaskView[]) => void;
export type Disposer = () => void;

export interface CreateScheduledTaskInput {
  readonly title: string;
  readonly prompt: string;
  readonly projectId: string;
  readonly intervalMinutes?: number;
  readonly dailyTime?: string;
  readonly threadMode?: "new_thread" | "continue" | "fresh_session";
}

export interface ProjectUpdateInput {
  readonly title?: string;
  readonly pinned?: boolean;
  readonly archived?: boolean;
}

function safeStringify(value: unknown): string | null {
  try {
    return JSON.stringify(value, (_key, item) => (typeof item === "bigint" ? item.toString() : item));
  } catch {
    return null;
  }
}

function newUuid(): string {
  const cryptoBag = (globalThis as { crypto?: { randomUUID?: () => string } }).crypto;
  if (cryptoBag && typeof cryptoBag.randomUUID === "function") {
    return cryptoBag.randomUUID();
  }
  return "xxxxxxxx-xxxx-4xxx-yxxx-xxxxxxxxxxxx".replace(/[xy]/g, (char) => {
    const rand = (Math.random() * 16) | 0;
    const value = char === "x" ? rand : (rand & 0x3) | 0x8;
    return value.toString(16);
  });
}

function projectShellState(environmentId: string, state: EnvironmentShellState): ShellSnapshot {
  return {
    environmentId,
    status: state.status,
    generation: state.generation,
    snapshotJson: Option.isSome(state.snapshot) ? safeStringify(state.snapshot.value) : null,
    error: Option.isSome(state.error) ? (state.error.value as string) : null,
  };
}

function projectShellStateView(environmentId: string, state: EnvironmentShellState): ShellView {
  return projectShellView(
    environmentId,
    state.status,
    state.generation,
    Option.isSome(state.snapshot) ? state.snapshot.value : null,
    Option.isSome(state.error) ? (state.error.value as string) : null,
  );
}

function isTransitionalEnvPhase(phase: string): boolean {
  const p = phase.toLowerCase();
  return p === "idle" || p === "connecting" || p === "backoff" || p === "reconnecting" || p === "probing";
}

function fingerprintEnvironments(list: readonly EnvironmentSummary[]): string {
  const parts: string[] = [];
  for (let i = 0; i < list.length; i++) {
    const e = list[i];
    parts.push(`${e.environmentId}|${e.phase}|${e.label}|${e.enabled ? 1 : 0}|${e.isCloud ? 1 : 0}|${e.errorDetail}`);
  }
  return parts.join("\n");
}

function isAppBackground(): boolean {
  try {
    return getNativeHost().currentAppState() === "background";
  } catch {
    return false;
  }
}

function buildModelSelectionPayload(sel: ModelSelectionInput): Record<string, unknown> {
  const instanceId =
    sel.providerInstanceId && sel.providerInstanceId.length > 0 ? sel.providerInstanceId : sel.provider;
  const out: Record<string, unknown> = {
    instanceId,
    provider: sel.provider,
    model: sel.model,
  };
  if (sel.providerInstanceId && sel.providerInstanceId.length > 0) {
    out["providerInstanceId"] = sel.providerInstanceId;
  }
  if (sel.effort && sel.effort.length > 0) {
    const optId = sel.effortOptionId && sel.effortOptionId.length > 0 ? sel.effortOptionId : "effort";
    out["options"] = [{ id: optId, value: sel.effort }];
  }
  return out;
}

export class T3Runtime {
  private readonly managed: ManagedRuntime<never, never>;
  private readonly shellStates = new Map<string, SubscriptionRef.SubscriptionRef<EnvironmentShellState>>();
  private readonly shellScopes = new Map<string, Scope.Closeable>();
  private readonly assetUrlCache = new Map<string, { url: string; expiresAt: number }>();
  private disposed = false;

  private constructor(managed: ManagedRuntime<never, never>) {
    this.managed = managed;
  }

  static create(host: NativeHost): T3Runtime {
    setNativeHost(host);
    installGlobals();
    const managed = ManagedRuntime.make(layerConnection) as unknown as ManagedRuntime<never, never>;
    return new T3Runtime(managed);
  }

  // ---- internal helpers ----

  private assertLive(): void {
    if (this.disposed) {
      throw new Error("T3Runtime has been disposed.");
    }
  }

  private runInEnvironment<A>(environmentId: string, effect: Effect.Effect<A, unknown, never>): Promise<A> {
    this.assertLive();
    return this.managed.runPromise(
      Effect.gen(function* () {
        const registry = yield* EnvironmentRegistry.EnvironmentRegistry;
        return yield* registry.run(environmentId as never, effect);
      }) as Effect.Effect<A, unknown, never>,
    );
  }

  private async shellStateFor(environmentId: string): Promise<SubscriptionRef.SubscriptionRef<EnvironmentShellState>> {
    const cached = this.shellStates.get(environmentId);
    if (cached !== undefined) return cached;
    const result = (await this.managed.runPromise(
      Effect.gen(function* () {
        const registry = yield* EnvironmentRegistry.EnvironmentRegistry;
        const scope = yield* Scope.make();
        const state = yield* registry
          .run(environmentId as never, makeEnvironmentShellState().pipe(Scope.provide(scope)))
          .pipe(Effect.onError(() => Scope.close(scope, Exit.void)));
        return { scope, state };
      }) as Effect.Effect<
        { scope: Scope.Closeable; state: SubscriptionRef.SubscriptionRef<EnvironmentShellState> },
        unknown,
        never
      >,
    )) as { scope: Scope.Closeable; state: SubscriptionRef.SubscriptionRef<EnvironmentShellState> };
    this.shellScopes.set(environmentId, result.scope);
    this.shellStates.set(environmentId, result.state);
    return result.state;
  }

  // ---- native utilities ----

  async openExternalUrl(url: string): Promise<void> {
    const host = getNativeHost();
    if (host.openExternalUrl) {
      await host.openExternalUrl(url);
    }
  }

  async copyToClipboard(text: string): Promise<void> {
    const host = getNativeHost();
    if (host.copyToClipboard) {
      await host.copyToClipboard(text);
    }
  }

  // ---- T3 Connect (Clerk OAuth + Email + Managed Relay) ----

  async initCloudAccount(): Promise<CloudAccountView | null> {
    this.assertLive();
    const account = await ohosClerk.restoreSession();
    if (account !== null) {
      void this.refreshCloudEnvironments().catch(() => undefined);
    }
    return account;
  }

  getCloudAccount(): CloudAccountView | null {
    return ohosClerk.getAccount();
  }

  watchCloudAccount(callback: CloudAccountWatcher): Disposer {
    this.assertLive();
    callback(ohosClerk.getAccount());
    return ohosClerk.onChange(callback);
  }

  /** Starts Google or GitHub OAuth and opens the system browser. Returns the auth URL & redirect URL. */
  async startCloudOAuth(
    strategy: "oauth_google" | "oauth_github",
    preferredRedirectUrl?: string,
  ): Promise<OAuthStartResult> {
    this.assertLive();
    const res = await ohosClerk.beginOAuth(strategy, preferredRedirectUrl);
    await this.openExternalUrl(res.authUrl);
    return res;
  }

  /** Completes OAuth from the deep-link callback URL and triggers cloud environment discovery. */
  async completeCloudOAuth(callbackUrl: string): Promise<CloudAccountView> {
    this.assertLive();
    const account = await ohosClerk.completeOAuthCallback(callbackUrl);
    void this.refreshCloudEnvironments().catch(() => undefined);
    return account;
  }

  async startCloudEmailSignIn(email: string): Promise<EmailSignInChallengeView> {
    this.assertLive();
    const challenge = await ohosClerk.startEmailSignIn(email);
    if (challenge.completed) {
      void this.refreshCloudEnvironments().catch(() => undefined);
    }
    return challenge;
  }

  async completeCloudEmailSignIn(
    signInId: string,
    strategy: string,
    secret: string,
  ): Promise<CloudAccountView> {
    this.assertLive();
    const account = await ohosClerk.attemptEmailFirstFactor(signInId, strategy, secret);
    void this.refreshCloudEnvironments().catch(() => undefined);
    return account;
  }

  async signOutCloud(): Promise<void> {
    this.assertLive();
    await this.managed
      .runPromise(
        Effect.gen(function* () {
          const registry = yield* EnvironmentRegistry.EnvironmentRegistry;
          const relay = yield* ManagedRelay.ManagedRelayClient;
          yield* registry.removeRelayEnvironments().pipe(Effect.catch(() => Effect.void));
          yield* relay.resetTokenCache.pipe(Effect.catch(() => Effect.void));
        }) as Effect.Effect<void, unknown, never>,
      )
      .catch(() => undefined);
    await ohosClerk.signOut();
  }

  async refreshCloudEnvironments(): Promise<void> {
    this.assertLive();
    await this.managed.runPromise(
      Effect.gen(function* () {
        const discovery = yield* Discovery.RelayEnvironmentDiscovery;
        yield* discovery.refresh;
      }) as Effect.Effect<void, unknown, never>,
    );
  }

  async listCloudEnvironments(): Promise<CloudEnvironmentView[]> {
    this.assertLive();
    const token = await ohosClerk.getToken(CLERK_RELAY_JWT_TEMPLATE);
    if (token === null) return [];

    return this.managed.runPromise(
      Effect.gen(function* () {
        const registry = yield* EnvironmentRegistry.EnvironmentRegistry;
        const discovery = yield* Discovery.RelayEnvironmentDiscovery;
        const relay = yield* ManagedRelay.ManagedRelayClient;

        const saved = yield* SubscriptionRef.get(registry.entries);
        const discState = yield* SubscriptionRef.get(discovery.state);
        const out: CloudEnvironmentView[] = [];
        const seen = new Set<string>();

        for (const entry of discState.environments.values()) {
          const env = entry.environment;
          seen.add(env.environmentId);
          out.push({
            environmentId: env.environmentId,
            label: env.label,
            availability: entry.availability,
            connected: saved.has(env.environmentId),
            providerKind: env.endpoint.providerKind,
            linkedAt: env.linkedAt,
            error: Option.isSome(entry.error) ? entry.error.value.message : "",
          });
        }

        // If discovery hasn't populated yet, query the relay directly so the UI always lists servers.
        if (out.length === 0) {
          const records = yield* relay.listEnvironments({ clerkToken: token });
          for (const env of records) {
            if (seen.has(env.environmentId)) continue;
            out.push({
              environmentId: env.environmentId,
              label: env.label,
              availability: "checking",
              connected: saved.has(env.environmentId),
              providerKind: env.endpoint.providerKind,
              linkedAt: env.linkedAt,
              error: "",
            });
          }
        }
        return out;
      }) as Effect.Effect<CloudEnvironmentView[], unknown, never>,
    );
  }

  async connectCloudEnvironment(environmentId: string, label: string): Promise<void> {
    this.assertLive();
    await this.managed.runPromise(
      Effect.gen(function* () {
        const registry = yield* EnvironmentRegistry.EnvironmentRegistry;
        yield* registry.register(
          new RelayConnectionRegistration({
            target: new RelayConnectionTarget({
              environmentId: environmentId as never,
              label,
            }),
          }),
        );
      }) as Effect.Effect<void, unknown, never>,
    );
  }

  async deregisterCloudEnvironment(environmentId: string): Promise<void> {
    this.assertLive();
    const token = await ohosClerk.getToken(CLERK_RELAY_JWT_TEMPLATE);
    if (token === null) {
      throw new Error("Sign in to T3 Connect first.");
    }
    await this.managed.runPromise(
      Effect.gen(function* () {
        const relay = yield* ManagedRelay.ManagedRelayClient;
        const discovery = yield* Discovery.RelayEnvironmentDiscovery;
        yield* relay.unlinkEnvironment({
          clerkToken: token,
          environmentId: environmentId as never,
        });
        yield* discovery.refresh.pipe(Effect.catch(() => Effect.void));
      }) as Effect.Effect<void, unknown, never>,
    );
  }

  async listCloudHostRequests(): Promise<CloudHostRequestView[]> {
    this.assertLive();
    const token = await ohosClerk.getToken(CLERK_RELAY_JWT_TEMPLATE);
    if (token === null) return [];
    return this.managed.runPromise(
      Effect.gen(function* () {
        const relay = yield* ManagedRelay.ManagedRelayClient;
        const rows = yield* relay.listHostRequests({ clerkToken: token });
        return rows.map((r) => {
          const obj = r as unknown as Record<string, unknown>;
          return {
            requestId: String(obj["id"] ?? obj["requestId"] ?? ""),
            label: String(obj["label"] ?? obj["hostname"] ?? "New machine"),
            hostKeyThumbprint: String(obj["hostKeyThumbprint"] ?? ""),
            status: String(obj["status"] ?? "pending"),
            createdAt: String(obj["createdAt"] ?? ""),
          };
        });
      }) as Effect.Effect<CloudHostRequestView[], unknown, never>,
    );
  }

  async decideCloudHostRequest(
    requestId: string,
    approve: boolean,
    hostKeyThumbprint: string = "",
  ): Promise<void> {
    this.assertLive();
    const token = await ohosClerk.getToken(CLERK_RELAY_JWT_TEMPLATE);
    if (token === null) {
      throw new Error("Sign in to T3 Connect first.");
    }
    await this.managed.runPromise(
      Effect.gen(function* () {
        const relay = yield* ManagedRelay.ManagedRelayClient;
        const discovery = yield* Discovery.RelayEnvironmentDiscovery;
        if (approve) {
          yield* relay.approveHostRequest({
            clerkToken: token,
            requestId: requestId as never,
            hostKeyThumbprint,
          });
        } else {
          yield* relay.rejectHostRequest({
            clerkToken: token,
            requestId: requestId as never,
          });
        }
        yield* discovery.refresh.pipe(Effect.catch(() => Effect.void));
      }) as Effect.Effect<void, unknown, never>,
    );
  }

  // ---- environments (pairing + catalog + connection phase) ----

  registerPairing(input: PairingInput): Promise<string> {
    this.assertLive();
    return this.managed.runPromise(
      Effect.gen(function* () {
        const onboarding = yield* ConnectionOnboarding.ConnectionOnboarding;
        return yield* onboarding.registerPairing(input);
      }) as Effect.Effect<string, unknown, never>,
    );
  }

  listEnvironments(): Promise<readonly EnvironmentSummary[]> {
    this.assertLive();
    return this.managed.runPromise(
      Effect.gen(function* () {
        const registry = yield* EnvironmentRegistry.EnvironmentRegistry;
        const entries = yield* SubscriptionRef.get(registry.entries);
        const result: EnvironmentSummary[] = [];
        for (const [environmentId, entry] of entries as Map<
          string,
          { enabled?: boolean; label?: string; target?: { label?: string; kind?: string }; routes?: Array<{ target?: { kind?: string } }> }
        >) {
          const state = yield* registry.state(environmentId as never).pipe(
            Effect.catch(() => Effect.succeed(undefined)),
          );
          const stateRec = (state ?? {}) as { phase?: string; error?: { detail?: string; message?: string } };
          const label = entry?.label ?? entry?.target?.label ?? environmentId;
          const isCloud =
            entry?.target?.kind === "relay" ||
            (Array.isArray(entry?.routes) && entry.routes.some((r) => r?.target?.kind === "relay"));
          result.push({
            environmentId,
            label,
            enabled: entry?.enabled ?? true,
            phase: stateRec.phase ?? "idle",
            errorDetail: stateRec.error?.detail ?? stateRec.error?.message ?? "",
            isCloud,
          });
        }
        return result;
      }) as Effect.Effect<readonly EnvironmentSummary[], unknown, never>,
    );
  }

  watchEnvironments(callback: EnvironmentsWatcher): Disposer {
    this.assertLive();
    let disposed = false;
    let fiber: Fiber.RuntimeFiber<void, unknown> | undefined;
    let pollTimer: ReturnType<typeof setTimeout> | undefined;
    let lastFingerprint: string | null = null;
    let inFlight = false;

    const clearPoll = (): void => {
      if (pollTimer !== undefined) {
        clearTimeout(pollTimer);
        pollTimer = undefined;
      }
    };

    const scheduleFollowup = (list: readonly EnvironmentSummary[]): void => {
      clearPoll();
      if (disposed || isAppBackground()) return;
      const needsFollowup = list.some((e) => e.enabled && isTransitionalEnvPhase(e.phase));
      if (needsFollowup) {
        pollTimer = setTimeout(() => {
          pollTimer = undefined;
          void push();
        }, 3000);
      }
    };

    const push = async (): Promise<void> => {
      if (disposed || inFlight) return;
      inFlight = true;
      try {
        const list = await this.listEnvironments().catch(() => [] as readonly EnvironmentSummary[]);
        if (disposed) return;
        const fp = fingerprintEnvironments(list);
        if (fp !== lastFingerprint) {
          lastFingerprint = fp;
          callback(list);
        }
        scheduleFollowup(list);
      } finally {
        inFlight = false;
      }
    };

    void push();

    let appStateSub: { remove(): void } | undefined;
    try {
      appStateSub = getNativeHost().onAppStateChange((state) => {
        if (disposed) return;
        if (state === "background") {
          clearPoll();
        } else {
          void push();
        }
      });
    } catch {
      // host unavailable
    }

    fiber = this.managed.runFork(
      Effect.gen(function* () {
        const registry = yield* EnvironmentRegistry.EnvironmentRegistry;
        yield* Stream.runForEach(SubscriptionRef.changes(registry.entries), () =>
          Effect.sync(() => {
            if (!disposed) void push();
          }),
        );
      }) as Effect.Effect<void, unknown, never>,
    );

    return () => {
      disposed = true;
      clearPoll();
      appStateSub?.remove();
      if (fiber !== undefined) {
        void this.managed.runPromise(Fiber.interrupt(fiber) as Effect.Effect<void, unknown, never>).catch(() => undefined);
      }
    };
  }

  removeEnvironment(environmentId: string): Promise<void> {
    this.shellStates.delete(environmentId);
    const scope = this.shellScopes.get(environmentId);
    if (scope !== undefined) {
      this.shellScopes.delete(environmentId);
      void this.managed.runPromise(Scope.close(scope, Exit.void) as Effect.Effect<void, unknown, never>).catch(() => undefined);
    }
    return this.managed.runPromise(
      Effect.gen(function* () {
        const registry = yield* EnvironmentRegistry.EnvironmentRegistry;
        return yield* registry.remove(environmentId as never);
      }) as Effect.Effect<void, unknown, never>,
    );
  }

  retryEnvironment(environmentId: string): Promise<void> {
    return this.runInEnvironment(
      environmentId,
      Effect.gen(function* () {
        const supervisor = yield* EnvironmentSupervisor.EnvironmentSupervisor;
        return yield* supervisor.retryNow;
      }) as Effect.Effect<void, unknown, never>,
    );
  }

  // ---- shell (session list) ----

  async getShell(environmentId: string): Promise<ShellSnapshot> {
    this.assertLive();
    const state = await this.shellStateFor(environmentId);
    const current = (await this.managed.runPromise(
      SubscriptionRef.get(state) as Effect.Effect<EnvironmentShellState, unknown, never>,
    )) as EnvironmentShellState;
    return projectShellState(environmentId, current);
  }

  watchShell(environmentId: string, callback: ShellWatcher): Disposer {
    this.assertLive();
    let disposed = false;
    let fiber: Fiber.RuntimeFiber<void, unknown> | undefined;
    const start = async (): Promise<void> => {
      const state = await this.shellStateFor(environmentId);
      if (disposed) return;
      const current = (await this.managed.runPromise(
        SubscriptionRef.get(state) as Effect.Effect<EnvironmentShellState, unknown, never>,
      )) as EnvironmentShellState;
      if (!disposed) callback(projectShellState(environmentId, current));
      fiber = this.managed.runFork(
        Stream.runForEach(SubscriptionRef.changes(state), (next) =>
          Effect.sync(() => {
            if (!disposed) callback(projectShellState(environmentId, next as EnvironmentShellState));
          }),
        ) as Effect.Effect<void, unknown, never>,
      );
    };
    void start().catch((error) => {
      const message = error instanceof Error ? error.message : String(error);
      try {
        getNativeHost().log("error", `watchShell(${environmentId}) failed: ${message}`);
      } catch {
        // host unavailable
      }
      if (!disposed) {
        callback({ environmentId, status: "empty", generation: 0, snapshotJson: null, error: message });
      }
    });
    return () => {
      disposed = true;
      if (fiber !== undefined) {
        void this.managed.runPromise(Fiber.interrupt(fiber) as Effect.Effect<void, unknown, never>).catch(() => undefined);
      }
    };
  }

  /**
   * Zero-copy shell watcher: projects `EnvironmentShellState` directly into plain view-models
   * (no `JSON.stringify` / `JSON.parse` roundtrip), deduplicates unchanged generations, and freezes
   * UI emissions while the app is backgrounded (flushing once on resume).
   */
  watchShellView(environmentId: string, callback: ShellViewWatcher): Disposer {
    this.assertLive();
    let disposed = false;
    let fiber: Fiber.RuntimeFiber<void, unknown> | undefined;
    let lastMetaKey = "";
    let lastSnapshotRef: unknown = undefined;
    let pendingState: EnvironmentShellState | null = null;

    const deliver = (next: EnvironmentShellState): void => {
      if (disposed) return;
      if (isAppBackground()) {
        pendingState = next;
        return;
      }
      const err = Option.isSome(next.error) ? (next.error.value as string) : "";
      const snapRef = Option.isSome(next.snapshot) ? next.snapshot.value : null;
      const metaKey = `${next.status}|${next.generation}|${err}`;
      if (metaKey === lastMetaKey && snapRef === lastSnapshotRef) {
        return;
      }
      lastMetaKey = metaKey;
      lastSnapshotRef = snapRef;
      callback(projectShellStateView(environmentId, next));
    };

    let appStateSub: { remove(): void } | undefined;
    try {
      appStateSub = getNativeHost().onAppStateChange((state) => {
        if (!disposed && state === "active" && pendingState !== null) {
          const flush = pendingState;
          pendingState = null;
          deliver(flush);
        }
      });
    } catch {
      // host unavailable
    }

    const start = async (): Promise<void> => {
      const state = await this.shellStateFor(environmentId);
      if (disposed) return;
      const current = (await this.managed.runPromise(
        SubscriptionRef.get(state) as Effect.Effect<EnvironmentShellState, unknown, never>,
      )) as EnvironmentShellState;
      deliver(current);
      fiber = this.managed.runFork(
        Stream.runForEach(SubscriptionRef.changes(state), (next) =>
          Effect.sync(() => {
            deliver(next as EnvironmentShellState);
          }),
        ) as Effect.Effect<void, unknown, never>,
      );
    };
    void start().catch((error) => {
      const message = error instanceof Error ? error.message : String(error);
      try {
        getNativeHost().log("error", `watchShellView(${environmentId}) failed: ${message}`);
      } catch {
        // host unavailable
      }
      if (!disposed) {
        callback({ environmentId, status: "empty", generation: 0, projects: [], threads: [], error: message });
      }
    });
    return () => {
      disposed = true;
      pendingState = null;
      appStateSub?.remove();
      if (fiber !== undefined) {
        void this.managed.runPromise(Fiber.interrupt(fiber) as Effect.Effect<void, unknown, never>).catch(() => undefined);
      }
    };
  }

  // ---- live incremental WebSocket thread streaming ----

  async getThreadSnapshot(environmentId: string, threadId: string): Promise<ThreadSnapshot | null> {
    this.assertLive();
    return this.runInEnvironment(
      environmentId,
      Effect.gen(function* () {
        const supervisor = yield* EnvironmentSupervisor.EnvironmentSupervisor;
        const prepared = yield* SubscriptionRef.get(supervisor.prepared);
        if (Option.isNone(prepared)) return null;
        const signer = yield* Effect.serviceOption(ManagedRelay.ManagedRelayDpopSigner);
        const snapshot = yield* BoundedThreadSnapshotLoader.fetchEnvironmentBoundedThreadSnapshot({
          prepared: prepared.value,
          threadId: threadId as never,
          signer,
        });
        return { threadId, snapshotJson: safeStringify(snapshot) ?? "{}" };
      }) as Effect.Effect<ThreadSnapshot | null, unknown, never>,
    );
  }

  watchThread(environmentId: string, threadId: string, callback: ThreadViewWatcher): Disposer {
    this.assertLive();
    let disposed = false;
    let streamState: ThreadStreamState = initialThreadStreamState;
    let flushTimer: ReturnType<typeof setTimeout> | undefined;
    let dirtyWhileBackground = false;

    const emitNow = (): void => {
      if (disposed || streamState.projection === null) return;
      if (isAppBackground()) {
        dirtyWhileBackground = true;
        return;
      }
      dirtyWhileBackground = false;
      callback(projectThreadView(streamState.projection, threadId));
    };

    const scheduleEmit = (): void => {
      if (disposed) return;
      if (isAppBackground()) {
        dirtyWhileBackground = true;
        return;
      }
      if (flushTimer !== undefined) return;
      flushTimer = setTimeout(() => {
        flushTimer = undefined;
        emitNow();
      }, 64);
    };

    let appStateSub: { remove(): void } | undefined;
    try {
      appStateSub = getNativeHost().onAppStateChange((state) => {
        if (disposed) return;
        if (state === "background") {
          if (flushTimer !== undefined) {
            clearTimeout(flushTimer);
            flushTimer = undefined;
            dirtyWhileBackground = true;
          }
        } else if (dirtyWhileBackground) {
          emitNow();
        }
      });
    } catch {
      // host unavailable
    }

    void this.getThreadSnapshot(environmentId, threadId)
      .then((snap) => {
        if (disposed || snap === null || streamState.projection !== null) return;
        try {
          const parsed = JSON.parse(snap.snapshotJson) as { projection?: unknown };
          if (parsed.projection !== undefined) {
            if (isAppBackground()) {
              dirtyWhileBackground = true;
            } else {
              callback(projectThreadView(parsed.projection, threadId));
            }
          }
        } catch {
          // ignore malformed preview
        }
      })
      .catch(() => undefined);

    const fiber = this.managed.runFork(
      Effect.gen(function* () {
        const registry = yield* EnvironmentRegistry.EnvironmentRegistry;
        const stream = subscribe(
          ORCHESTRATION_V2_WS_METHODS.subscribeThread,
          { threadId: threadId as never } as never,
        );
        yield* registry.run(
          environmentId as never,
          Stream.runForEach(stream, (item) =>
            Effect.sync(() => {
              if (disposed) return;
              streamState = applyThreadStreamItem(streamState, item as OrchestrationV2ThreadStreamItem);
              if ((item as { kind?: string }).kind === "text-delta") {
                scheduleEmit();
              } else {
                if (flushTimer !== undefined) {
                  clearTimeout(flushTimer);
                  flushTimer = undefined;
                }
                emitNow();
              }
            }),
          ) as Effect.Effect<void, unknown, never>,
        );
      }) as Effect.Effect<void, unknown, never>,
    );

    return () => {
      disposed = true;
      appStateSub?.remove();
      if (flushTimer !== undefined) {
        clearTimeout(flushTimer);
        flushTimer = undefined;
      }
      void this.managed.runPromise(Fiber.interrupt(fiber) as Effect.Effect<void, unknown, never>).catch(() => undefined);
    };
  }

  watchThreadSnapshot(
    environmentId: string,
    threadId: string,
    callback: ThreadWatcher,
  ): Disposer {
    return this.watchThread(environmentId, threadId, (view) => {
      callback({ threadId, snapshotJson: JSON.stringify(view) });
    });
  }

  // ---- commands ----

  async uploadAttachment(
    environmentId: string,
    attachment: LocalAttachmentUploadRequest,
  ): Promise<UploadedAttachmentRef> {
    const host = getNativeHost();
    if (typeof host.uploadLocalFile !== "function") {
      throw new Error("Attachment upload is not supported on this host.");
    }
    const maxBytes = attachment.kind === "image" ? 10 * 1024 * 1024 : 50 * 1024 * 1024;
    if (!Number.isInteger(attachment.sizeBytes) || attachment.sizeBytes < 1) {
      throw new Error(`Attachment '${attachment.name}' is empty.`);
    }
    if (attachment.sizeBytes > maxBytes) {
      const limitLabel = attachment.kind === "image" ? "10 MB" : "50 MB";
      throw new Error(`Attachment '${attachment.name}' exceeds the ${limitLabel} limit.`);
    }
    const mintInput =
      attachment.kind === "image"
        ? {
            type: "image" as const,
            name: attachment.name,
            mimeType: attachment.mimeType,
            sizeBytes: attachment.sizeBytes,
          }
        : {
            type: "file" as const,
            name: attachment.name,
            mimeType: attachment.mimeType,
            sizeBytes: attachment.sizeBytes,
          };

    const minted = await this.runInEnvironment(
      environmentId,
      Effect.gen(function* () {
        const supervisor = yield* EnvironmentSupervisor.EnvironmentSupervisor;
        const prepared = yield* SubscriptionRef.get(supervisor.prepared);
        if (Option.isNone(prepared)) {
          throw new Error("The environment is not connected.");
        }
        const res = (yield* request(
          WS_METHODS.attachmentsCreateUploadUrl,
          mintInput as never,
        )) as { attachmentId?: string; relativeUrl?: string };
        if (
          typeof res?.attachmentId !== "string" ||
          res.attachmentId.length === 0 ||
          typeof res?.relativeUrl !== "string" ||
          res.relativeUrl.length === 0
        ) {
          throw new Error("Server did not return a valid attachment upload URL.");
        }
        const fullUrl = new URL(res.relativeUrl, prepared.value.httpBaseUrl).toString();
        return { attachmentId: res.attachmentId, fullUrl };
      }) as Effect.Effect<{ attachmentId: string; fullUrl: string }, unknown, never>,
    );

    let status: number;
    try {
      status = await host.uploadLocalFile(
        minted.fullUrl,
        attachment.localPath,
        attachment.mimeType,
        attachment.sizeBytes,
      );
    } catch (error) {
      await this.deletePendingAttachment(environmentId, minted.attachmentId).catch(() => undefined);
      const detail = error instanceof Error ? error.message : String(error);
      throw new Error(`Could not upload '${attachment.name}': ${detail}`);
    }

    if (status < 200 || status >= 300) {
      await this.deletePendingAttachment(environmentId, minted.attachmentId).catch(() => undefined);
      throw new Error(`Upload failed for '${attachment.name}' (HTTP ${status}).`);
    }

    return {
      type: attachment.kind,
      id: minted.attachmentId,
      name: attachment.name,
      mimeType: attachment.mimeType,
      sizeBytes: attachment.sizeBytes,
    };
  }

  deletePendingAttachment(environmentId: string, attachmentId: string): Promise<void> {
    return this.runInEnvironment(
      environmentId,
      request(WS_METHODS.attachmentsDelete, { attachmentId } as never) as Effect.Effect<
        void,
        unknown,
        never
      >,
    );
  }

  sendMessage(environmentId: string, threadId: string, text: string, options: SendMessageOptions = {}): Promise<void> {
    const input: Record<string, unknown> = {
      threadId,
      runtimeMode: options.runtimeMode ?? "full-access",
      interactionMode: options.interactionMode ?? "default",
      message: {
        messageId: MessageId.make(newUuid()),
        role: "user",
        text,
        attachments: options.attachments ?? [],
        ...(options.context === undefined ? {} : { context: options.context }),
      },
    };
    if (options.modelSelection !== undefined) {
      input["modelSelection"] = options.modelSelection;
    }
    if (options.dispatchMode !== undefined) {
      input["dispatchMode"] = options.dispatchMode;
    }
    return this.runInEnvironment(
      environmentId,
      operations.startThreadTurn(input as never) as Effect.Effect<void, unknown, never>,
    );
  }

  approvePlan(
    environmentId: string,
    threadId: string,
    planId: string,
    runtimeMode: string = "full-access",
  ): Promise<void> {
    const input: Record<string, unknown> = {
      threadId,
      runtimeMode,
      interactionMode: "default",
      sourceProposedPlan: { threadId, planId },
      message: {
        messageId: MessageId.make(newUuid()),
        role: "user",
        text: "Please implement the proposed plan.",
        attachments: [],
      },
    };
    return this.runInEnvironment(
      environmentId,
      operations.startThreadTurn(input as never) as Effect.Effect<void, unknown, never>,
    );
  }

  stopThread(environmentId: string, threadId: string, runId?: string): Promise<void> {
    return this.runInEnvironment(
      environmentId,
      operations.interruptThreadTurn({
        threadId,
        ...(runId === undefined || runId.length === 0 ? {} : { runId }),
      } as never) as Effect.Effect<void, unknown, never>,
    );
  }

  resumeThreadQueue(environmentId: string, threadId: string, runId?: string): Promise<void> {
    return this.runInEnvironment(
      environmentId,
      operations.resumeThreadQueue({
        threadId,
        ...(runId === undefined || runId.length === 0 ? {} : { runId }),
      } as never) as Effect.Effect<void, unknown, never>,
    );
  }

  promoteQueuedRun(
    environmentId: string,
    threadId: string,
    queuedRunId: string,
    targetRunId: string,
  ): Promise<void> {
    return this.runInEnvironment(
      environmentId,
      operations.promoteQueuedRun({
        threadId,
        queuedRunId,
        targetRunId,
      } as never) as Effect.Effect<void, unknown, never>,
    );
  }

  cancelQueuedRun(environmentId: string, threadId: string, runId: string): Promise<void> {
    return this.runInEnvironment(
      environmentId,
      operations.cancelQueuedRun({
        threadId,
        runId,
      } as never) as Effect.Effect<void, unknown, never>,
    );
  }

  reorderQueuedRun(
    environmentId: string,
    threadId: string,
    runId: string,
    beforeRunId: string | null,
  ): Promise<void> {
    return this.runInEnvironment(
      environmentId,
      operations.reorderQueuedRun({
        threadId,
        runId,
        beforeRunId,
      } as never) as Effect.Effect<void, unknown, never>,
    );
  }

  editQueuedRun(environmentId: string, threadId: string, runId: string, text: string): Promise<void> {
    return this.runInEnvironment(
      environmentId,
      operations.editQueuedRun({
        threadId,
        runId,
        text,
      } as never) as Effect.Effect<void, unknown, never>,
    );
  }

  async createThread(environmentId: string, options: CreateThreadOptions): Promise<string> {
    const threadId = ThreadId.make(newUuid());
    const overview = await this.getServerOverview(environmentId).catch(() => null);
    let providerInstanceId = options.providerInstanceId ?? "";
    let provider = "";
    let model = options.model ?? "";

    if (overview !== null && overview.providers.length > 0) {
      const picked =
        (providerInstanceId.length > 0
          ? overview.providers.find((p) => p.instanceId === providerInstanceId)
          : undefined) ?? overview.providers[0];
      providerInstanceId = picked.instanceId;
      provider = picked.driver;
      if (model.length === 0) {
        model = picked.defaultModel || (picked.models[0]?.id ?? "Default");
      }
    }
    if (provider.length === 0) provider = "claudeAgent";
    if (model.length === 0) model = "Default";

    const modelSelection = buildModelSelectionPayload({
      provider,
      providerInstanceId,
      model,
      effort: options.effort,
    });

    const input = {
      threadId,
      projectId: options.projectId,
      title: options.title && options.title.trim().length > 0 ? options.title.trim() : "New chat",
      modelSelection,
      runtimeMode: options.runtimeMode ?? "full-access",
      interactionMode: options.interactionMode ?? "default",
      branch: options.branch && options.branch.length > 0 ? options.branch : null,
      worktreePath: options.worktreePath && options.worktreePath.length > 0 ? options.worktreePath : null,
    };

    await this.runInEnvironment(
      environmentId,
      operations.createThread(input as never) as Effect.Effect<void, unknown, never>,
    );
    return threadId;
  }

  setThreadModel(environmentId: string, threadId: string, selection: ModelSelectionInput): Promise<void> {
    return this.runInEnvironment(
      environmentId,
      operations.updateThreadMetadata({
        threadId,
        modelSelection: buildModelSelectionPayload(selection),
      } as never) as Effect.Effect<void, unknown, never>,
    );
  }

  setThreadRuntimeMode(environmentId: string, threadId: string, runtimeMode: string): Promise<void> {
    return this.runInEnvironment(
      environmentId,
      operations.setThreadRuntimeMode({ threadId, runtimeMode } as never) as Effect.Effect<void, unknown, never>,
    );
  }

  setThreadInteractionMode(environmentId: string, threadId: string, interactionMode: string): Promise<void> {
    return this.runInEnvironment(
      environmentId,
      operations.setThreadInteractionMode({ threadId, interactionMode } as never) as Effect.Effect<
        void,
        unknown,
        never
      >,
    );
  }

  renameThread(environmentId: string, threadId: string, title: string): Promise<void> {
    return this.runInEnvironment(
      environmentId,
      operations.updateThreadMetadata({ threadId, title } as never) as Effect.Effect<void, unknown, never>,
    );
  }

  visitThread(environmentId: string, threadId: string): Promise<void> {
    return this.runInEnvironment(
      environmentId,
      operations.visitThread({
        threadId,
        visitedAt: new Date().toISOString(),
        opened: true,
      } as never) as Effect.Effect<void, unknown, never>,
    );
  }

  respondToApproval(
    environmentId: string,
    input: { threadId: string; requestId: string; decision: unknown; feedback?: string },
  ): Promise<void> {
    return this.runInEnvironment(
      environmentId,
      operations.respondToThreadApproval(input as never) as Effect.Effect<void, unknown, never>,
    );
  }

  respondToUserInput(
    environmentId: string,
    input: { threadId: string; requestId: string; answers: unknown; attachmentsByQuestionId?: unknown },
  ): Promise<void> {
    return this.runInEnvironment(
      environmentId,
      operations.respondToThreadUserInput(input as never) as Effect.Effect<void, unknown, never>,
    );
  }

  dismissUserInput(
    environmentId: string,
    input: { threadId: string; requestId: string },
  ): Promise<void> {
    return this.runInEnvironment(
      environmentId,
      operations.dismissThreadUserInput(input as never) as Effect.Effect<void, unknown, never>,
    );
  }

  deleteThread(environmentId: string, threadId: string): Promise<void> {
    return this.runInEnvironment(
      environmentId,
      operations.deleteThread({ threadId } as never) as Effect.Effect<void, unknown, never>,
    );
  }

  pinThread(environmentId: string, threadId: string, pinned: boolean): Promise<void> {
    const command = pinned ? operations.pinThread : operations.unpinThread;
    return this.runInEnvironment(environmentId, command({ threadId } as never) as Effect.Effect<void, unknown, never>);
  }

  archiveThread(environmentId: string, threadId: string): Promise<void> {
    return this.runInEnvironment(
      environmentId,
      operations.archiveThread({ threadId } as never) as Effect.Effect<void, unknown, never>,
    );
  }

  unarchiveThread(environmentId: string, threadId: string): Promise<void> {
    return this.runInEnvironment(
      environmentId,
      operations.unarchiveThread({ threadId } as never) as Effect.Effect<void, unknown, never>,
    );
  }

  settleThread(environmentId: string, threadId: string): Promise<void> {
    return this.runInEnvironment(
      environmentId,
      operations.settleThread({ threadId } as never) as Effect.Effect<void, unknown, never>,
    );
  }

  unsettleThread(environmentId: string, threadId: string): Promise<void> {
    return this.runInEnvironment(
      environmentId,
      operations.unsettleThread({ threadId, reason: "user" } as never) as Effect.Effect<void, unknown, never>,
    );
  }

  // ---- Phase 2: Workspace (Git / Commits / Diff / Thread Diff / Files) ----

  async getGitStatus(environmentId: string, cwd: string): Promise<GitStatusView> {
    const raw = await this.runInEnvironment(
      environmentId,
      request(WS_METHODS.vcsRefreshStatus, { cwd, localOnly: true } as never) as Effect.Effect<unknown, unknown, never>,
    );
    return projectGitStatus(raw);
  }

  async getBranchCommits(environmentId: string, cwd: string): Promise<CommitView[]> {
    const raw = await this.runInEnvironment(
      environmentId,
      request(WS_METHODS.reviewGetBranchCommits, { cwd } as never) as Effect.Effect<unknown, unknown, never>,
    );
    return projectCommits(raw);
  }

  async getThreadDiff(environmentId: string, threadId: string): Promise<ThreadDiffBundleView> {
    const raw = await this.runInEnvironment(
      environmentId,
      request(ORCHESTRATION_V2_WS_METHODS.getFullThreadDiff, { threadId } as never) as Effect.Effect<
        { diff?: string },
        unknown,
        never
      >,
    );
    return parseUnifiedDiff(raw?.diff ?? "");
  }

  async getFileDiff(
    environmentId: string,
    cwd: string,
    filePath: string,
    changeType: "added" | "modified" | "deleted" | "renamed" = "modified",
    oldPath?: string,
  ): Promise<FileDiffView> {
    const raw = await this.runInEnvironment(
      environmentId,
      request(WS_METHODS.reviewGetDiffFileContents, {
        cwd,
        sourceKind: "working-tree",
        changeType,
        baseRef: null,
        headRef: null,
        oldPath: oldPath && oldPath.length > 0 ? oldPath : filePath,
        newPath: filePath,
      } as never) as Effect.Effect<{ oldContents?: string; newContents?: string }, unknown, never>,
    );
    return buildLineDiff(filePath, raw?.oldContents ?? "", raw?.newContents ?? "");
  }

  async listFiles(environmentId: string, cwd: string, directoryPath?: string): Promise<FileEntryView[]> {
    const raw = await this.runInEnvironment(
      environmentId,
      request(WS_METHODS.projectsListEntries, {
        cwd,
        ...(directoryPath && directoryPath.length > 0 ? { directoryPath } : {}),
      } as never) as Effect.Effect<unknown, unknown, never>,
    );
    return projectFileEntries(raw);
  }

  async readFile(environmentId: string, cwd: string, relativePath: string): Promise<FileContentView> {
    const raw = await this.runInEnvironment(
      environmentId,
      request(WS_METHODS.projectsReadFile, {
        cwd,
        relativePath,
        allowMissing: true,
      } as never) as Effect.Effect<{ relativePath?: string; content?: string; truncated?: boolean }, unknown, never>,
    );
    return {
      path: raw?.relativePath ?? relativePath,
      content: raw?.content ?? "",
      truncated: raw?.truncated === true,
    };
  }

  async gitPull(environmentId: string, cwd: string): Promise<void> {
    await this.runInEnvironment(
      environmentId,
      request(WS_METHODS.vcsPull, { cwd } as never) as Effect.Effect<unknown, unknown, never>,
    );
  }

  // ---- Phase 3: Terminal PTY & Previews ----

  attachTerminal(
    environmentId: string,
    threadId: string,
    terminalId: string,
    cwd: string,
    cols: number,
    rows: number,
    onOutput: TerminalOutputCallback,
    onExit?: TerminalExitCallback,
  ): Disposer {
    this.assertLive();
    let disposed = false;
    const fiber = this.managed.runFork(
      Effect.gen(function* () {
        const registry = yield* EnvironmentRegistry.EnvironmentRegistry;
        const stream = subscribe(
          WS_METHODS.terminalAttach,
          {
            threadId,
            terminalId,
            cwd,
            cols,
            rows,
            restartIfNotRunning: true,
          } as never,
        );
        yield* registry.run(
          environmentId as never,
          Stream.runForEach(stream, (eventRaw) =>
            Effect.sync(() => {
              if (disposed || eventRaw === null || typeof eventRaw !== "object") return;
              const ev = eventRaw as Record<string, unknown>;
              const type = typeof ev["type"] === "string" ? ev["type"] : "";
              if (type === "snapshot" || type === "attached") {
                const snap =
                  typeof ev["history"] === "string"
                    ? ev["history"]
                    : typeof ev["data"] === "string"
                      ? ev["data"]
                      : "";
                onOutput(snap, true);
              } else if (type === "output" && typeof ev["data"] === "string") {
                onOutput(ev["data"], false);
              } else if (type === "cleared") {
                onOutput("", true);
              } else if (type === "exited" && onExit !== undefined) {
                onExit(typeof ev["exitCode"] === "number" ? ev["exitCode"] : null);
              }
            }),
          ) as Effect.Effect<void, unknown, never>,
        );
      }) as Effect.Effect<void, unknown, never>,
    );
    return () => {
      disposed = true;
      void this.managed.runPromise(Fiber.interrupt(fiber) as Effect.Effect<void, unknown, never>).catch(() => undefined);
    };
  }

  writeTerminal(environmentId: string, threadId: string, terminalId: string, data: string): Promise<void> {
    return this.runInEnvironment(
      environmentId,
      request(WS_METHODS.terminalWrite, { threadId, terminalId, data } as never) as Effect.Effect<void, unknown, never>,
    );
  }

  resizeTerminal(environmentId: string, threadId: string, terminalId: string, cols: number, rows: number): Promise<void> {
    return this.runInEnvironment(
      environmentId,
      request(WS_METHODS.terminalResize, { threadId, terminalId, cols, rows } as never) as Effect.Effect<void, unknown, never>,
    );
  }

  closeTerminal(environmentId: string, threadId: string, terminalId: string): Promise<void> {
    return this.runInEnvironment(
      environmentId,
      request(WS_METHODS.terminalClose, { threadId, terminalId } as never) as Effect.Effect<void, unknown, never>,
    );
  }

  async listPreviews(environmentId: string, threadId: string): Promise<PreviewSessionView[]> {
    const raw = await this.runInEnvironment(
      environmentId,
      request(WS_METHODS.previewList, { threadId } as never) as Effect.Effect<unknown, unknown, never>,
    );
    return projectPreviews(raw);
  }

  // ---- Phase 4: Forge (PRs, Issues, Workflows, Usage Limits & Analytics, Image Assets) ----

  async getServerOverview(environmentId: string): Promise<ServerOverviewView> {
    const config = await this.runInEnvironment(
      environmentId,
      request(WS_METHODS.serverGetConfig, {} as never) as Effect.Effect<unknown, unknown, never>,
    ).catch(() =>
      this.runInEnvironment(
        environmentId,
        getInitialServerConfig() as Effect.Effect<unknown, unknown, never>,
      ),
    );
    return projectServerOverview(config);
  }

  async getUsageLimits(environmentId: string, forceRefresh: boolean = false): Promise<UsageSummaryView[]> {
    if (forceRefresh) {
      await this.runInEnvironment(
        environmentId,
        request(WS_METHODS.serverRefreshProviders, { limitsOnly: true } as never) as Effect.Effect<
          unknown,
          unknown,
          never
        >,
      ).catch(() => undefined);
    }
    const overview = await this.getServerOverview(environmentId);
    return overview.usage;
  }

  async getUsageAnalytics(environmentId: string, days: number = 30): Promise<UsageAnalyticsView> {
    const clampedDays = Math.max(1, Math.min(365, Math.round(days)));
    const now = new Date();
    const pad = (n: number): string => (n < 10 ? `0${n}` : `${n}`);
    const fmtDay = (d: Date): string => `${d.getFullYear()}-${pad(d.getMonth() + 1)}-${pad(d.getDate())}`;
    const sinceDate = new Date(now.getTime() - (clampedDays - 1) * 86_400_000);
    let timeZone = "UTC";
    try {
      const resolved = Intl.DateTimeFormat().resolvedOptions().timeZone;
      if (typeof resolved === "string" && resolved.length > 0) {
        timeZone = resolved;
      }
    } catch {
      timeZone = "UTC";
    }
    const payload: Record<string, unknown> = {
      sinceDay: fmtDay(sinceDate),
      untilDay: fmtDay(now),
      timeZone,
      resolution: clampedDays <= 1 ? "hour" : "day",
      awaitRefresh: true,
    };
    if (clampedDays <= 1) {
      payload["sinceTime"] = new Date(now.getTime() - 24 * 3_600_000).toISOString();
      payload["untilTime"] = now.toISOString();
    }
    const raw = await this.runInEnvironment(
      environmentId,
      request(WS_METHODS.serverGetUsageSummary, payload as never) as Effect.Effect<unknown, unknown, never>,
    );
    return projectUsageAnalytics(raw, clampedDays);
  }

  async resolveAssetImageUrl(environmentId: string, req: AssetImageRequest): Promise<string | null> {
    const rawSrc = (req.urlOrPath ?? "").trim();
    if (rawSrc.startsWith("data:image/")) {
      return rawSrc;
    }
    if (rawSrc.startsWith("http://") || rawSrc.startsWith("https://")) {
      return rawSrc;
    }
    if (rawSrc.startsWith("//")) {
      return `https:${rawSrc}`;
    }
    if (environmentId.length === 0) {
      return null;
    }

    let normalizedPath = rawSrc;
    if (normalizedPath.startsWith("file:///")) {
      const stripped = normalizedPath.slice("file:///".length);
      normalizedPath = /^[A-Za-z]:[\\/]/.test(stripped) ? stripped : `/${stripped}`;
    } else if (normalizedPath.startsWith("file://")) {
      normalizedPath = normalizedPath.slice("file://".length);
    }
    try {
      if (normalizedPath.includes("%")) {
        normalizedPath = decodeURIComponent(normalizedPath);
      }
    } catch {
      // keep raw path if not valid percent-encoding
    }

    let resource: Record<string, unknown> | null = null;
    if (req.kind === "attachment" && req.attachmentId && req.attachmentId.length > 0) {
      resource = {
        _tag: "attachment",
        attachmentId: req.attachmentId,
        disposition: "inline",
      };
      if (req.fileName && req.fileName.length > 0) resource["fileName"] = req.fileName;
      if (req.mimeType && req.mimeType.length > 0) resource["mimeType"] = req.mimeType;
    } else if (normalizedPath.length > 0) {
      if (req.threadId && req.threadId.length > 0) {
        resource = {
          _tag: "media-file",
          threadId: req.threadId,
          path: normalizedPath,
        };
      } else if (req.cwd && req.cwd.length > 0) {
        resource = {
          _tag: "draft-workspace-file",
          cwd: req.cwd,
          path: normalizedPath,
        };
      }
    }
    if (resource === null) {
      return null;
    }

    const cacheKey = `${environmentId}:${JSON.stringify(resource)}`;
    const cached = this.assetUrlCache.get(cacheKey);
    if (cached !== undefined && cached.expiresAt > Date.now() + 60_000) {
      return cached.url;
    }

    const minted = await this.runInEnvironment(
      environmentId,
      Effect.gen(function* () {
        const supervisor = yield* EnvironmentSupervisor.EnvironmentSupervisor;
        const prepared = yield* SubscriptionRef.get(supervisor.prepared);
        if (Option.isNone(prepared)) return null;
        const res = (yield* request(WS_METHODS.assetsCreateUrl, { resource } as never)) as {
          relativeUrl?: string;
          expiresAt?: number;
        };
        if (typeof res?.relativeUrl !== "string" || res.relativeUrl.length === 0) {
          return null;
        }
        try {
          const fullUrl = new URL(res.relativeUrl, prepared.value.httpBaseUrl).toString();
          return {
            url: fullUrl,
            expiresAt: typeof res.expiresAt === "number" ? res.expiresAt : Date.now() + 20 * 60_000,
          };
        } catch {
          return null;
        }
      }) as Effect.Effect<{ url: string; expiresAt: number } | null, unknown, never>,
    ).catch(() => null);

    if (minted === null) {
      return null;
    }
    if (this.assetUrlCache.size >= 256) {
      const oldest = this.assetUrlCache.keys().next().value;
      if (oldest !== undefined) this.assetUrlCache.delete(oldest);
    }
    this.assetUrlCache.set(cacheKey, minted);
    return minted.url;
  }

  // ---- Phase 5: Full Client Preferences, Cache Storage, Diagnostics & Server Settings ----

  async loadClientPreferencesJson(): Promise<string | null> {
    const host = getNativeHost();
    const raw = await host.getSecureItem("t3code.client.preferences");
    return raw !== undefined && raw.length > 0 ? raw : null;
  }

  async saveClientPreferencesJson(json: string): Promise<void> {
    const host = getNativeHost();
    await host.setSecureItem("t3code.client.preferences", json);
  }

  async loadComposerDraftsJson(): Promise<string | null> {
    const host = getNativeHost();
    const raw = await host.readCacheFile("composer_drafts.json").catch(() => undefined);
    return raw !== undefined && raw.length > 0 ? raw : null;
  }

  async saveComposerDraftsJson(json: string): Promise<void> {
    const host = getNativeHost();
    await host.writeCacheFile("composer_drafts.json", json).catch(() => undefined);
  }

  async getCacheSizeBytes(relativeDir = ""): Promise<number> {
    const host = getNativeHost();
    return host.cacheFilesSize(relativeDir);
  }

  async clearCacheFiles(relativePath = ""): Promise<void> {
    const host = getNativeHost();
    await host.removeCacheFiles(relativePath);
  }

  async getDiagnosticsReport(): Promise<string> {
    const host = getNativeHost();
    const info = host.deviceInfo();
    const net = host.currentNetworkPath();
    const envs = await this.listEnvironments().catch(() => [] as readonly EnvironmentSummary[]);
    const cacheBytes = await host.cacheFilesSize("").catch(() => 0);
    const cloud = ohosClerk.getAccount();
    const lines: string[] = [
      `T3 Code HarmonyOS Diagnostics`,
      `Timestamp: ${new Date().toISOString()}`,
      `App: ${info.appVersion} (${info.os} ${info.osVersion}, ${info.deviceType} / ${info.label})`,
      `Network: ${net.status} (${net.kind})`,
      `T3 Account: ${cloud !== null ? (cloud.email || cloud.userId) : "Signed out"}`,
      `Cache size: ${cacheBytes} bytes`,
      `Environments (${envs.length}):`,
    ];
    for (const e of envs) {
      lines.push(`  - ${e.label} [${e.environmentId}] phase=${e.phase} cloud=${e.isCloud}${e.errorDetail ? ` err=${e.errorDetail}` : ""}`);
    }
    return lines.join("\n");
  }

  async getServerSettings(environmentId: string): Promise<ServerSettingsView> {
    const config = await this.runInEnvironment(
      environmentId,
      request(WS_METHODS.serverGetConfig, {} as never) as Effect.Effect<unknown, unknown, never>,
    ).catch(() =>
      this.runInEnvironment(
        environmentId,
        getInitialServerConfig() as Effect.Effect<unknown, unknown, never>,
      ),
    );
    return projectServerSettings(config);
  }

  async updateServerSettings(
    environmentId: string,
    patch: Record<string, unknown>,
  ): Promise<ServerSettingsView> {
    const updated = await this.runInEnvironment(
      environmentId,
      request(WS_METHODS.serverUpdateSettings, { patch } as never) as Effect.Effect<unknown, unknown, never>,
    );
    const config = await this.runInEnvironment(
      environmentId,
      request(WS_METHODS.serverGetConfig, {} as never) as Effect.Effect<unknown, unknown, never>,
    ).catch(() => ({}));
    return projectServerSettings(config, updated);
  }

  async refreshServerProviders(environmentId: string): Promise<ServerSettingsView> {
    await this.runInEnvironment(
      environmentId,
      request(WS_METHODS.serverRefreshProviders, {} as never) as Effect.Effect<unknown, unknown, never>,
    );
    return this.getServerSettings(environmentId);
  }

  async startProviderAuth(environmentId: string, instanceId: string): Promise<string> {
    const raw = await this.runInEnvironment(
      environmentId,
      request(WS_METHODS.providerAuthStart, { instanceId } as never) as Effect.Effect<unknown, unknown, never>,
    );
    if (raw !== null && typeof raw === "object") {
      const r = raw as Record<string, unknown>;
      const authUrl = typeof r["authorizationUrl"] === "string" ? r["authorizationUrl"] : "";
      if (authUrl.length > 0) {
        await this.openExternalUrl(authUrl);
        return authUrl;
      }
      const interaction = r["interaction"] as Record<string, unknown> | undefined;
      if (interaction && typeof interaction["url"] === "string" && interaction["url"].length > 0) {
        await this.openExternalUrl(interaction["url"]);
        return interaction["url"];
      }
      if (typeof r["message"] === "string" && r["message"].length > 0) {
        return r["message"];
      }
    }
    return "Authentication flow started on server.";
  }

  async logoutProviderAuth(environmentId: string, instanceId: string): Promise<void> {
    await this.runInEnvironment(
      environmentId,
      request(WS_METHODS.providerAuthLogout, { instanceId } as never) as Effect.Effect<unknown, unknown, never>,
    );
  }

  async updateProject(
    environmentId: string,
    projectId: string,
    input: ProjectUpdateInput,
  ): Promise<void> {
    const payload: Record<string, unknown> = {
      type: "project.update",
      commandId: `cmd-${newUuid()}`,
      projectId,
    };
    if (input.title !== undefined) payload["title"] = input.title;
    if (input.pinned !== undefined) payload["pinned"] = input.pinned;
    if (input.archived !== undefined) payload["archived"] = input.archived;
    await this.runInEnvironment(
      environmentId,
      request(WS_METHODS.projectsMutate, payload as never) as Effect.Effect<unknown, unknown, never>,
    );
  }

  async deleteProject(environmentId: string, projectId: string): Promise<void> {
    await this.runInEnvironment(
      environmentId,
      request(WS_METHODS.projectsMutate, {
        type: "project.delete",
        commandId: `cmd-${newUuid()}`,
        projectId,
        force: true,
      } as never) as Effect.Effect<unknown, unknown, never>,
    );
  }

  async createProject(environmentId: string, title: string, workspaceRoot: string): Promise<void> {
    await this.runInEnvironment(
      environmentId,
      request(WS_METHODS.projectsMutate, {
        type: "project.create",
        commandId: `cmd-${newUuid()}`,
        projectId: `proj-${newUuid()}`,
        title,
        workspaceRoot,
      } as never) as Effect.Effect<unknown, unknown, never>,
    );
  }

  watchScheduledTasks(environmentId: string, callback: ScheduledTasksWatcher): Disposer {
    this.assertLive();
    let disposed = false;
    let pendingRaw: unknown = undefined;
    let hasPending = false;

    let appStateSub: { remove(): void } | undefined;
    try {
      appStateSub = getNativeHost().onAppStateChange((state) => {
        if (!disposed && state === "active" && hasPending) {
          const raw = pendingRaw;
          pendingRaw = undefined;
          hasPending = false;
          callback(projectScheduledTasks(raw));
        }
      });
    } catch {
      // host unavailable
    }

    const fiber = this.managed.runFork(
      Effect.gen(function* () {
        const registry = yield* EnvironmentRegistry.EnvironmentRegistry;
        const stream = subscribe(WS_METHODS.scheduledTasksSubscribe, {} as never);
        yield* registry.run(
          environmentId as never,
          Stream.runForEach(stream, (update) =>
            Effect.sync(() => {
              if (disposed) return;
              if (isAppBackground()) {
                pendingRaw = update;
                hasPending = true;
                return;
              }
              callback(projectScheduledTasks(update));
            }),
          ) as Effect.Effect<void, unknown, never>,
        );
      }) as Effect.Effect<void, unknown, never>,
    );
    return () => {
      disposed = true;
      pendingRaw = undefined;
      hasPending = false;
      appStateSub?.remove();
      void this.managed.runPromise(Fiber.interrupt(fiber) as Effect.Effect<void, unknown, never>).catch(() => undefined);
    };
  }

  async setScheduledTaskEnabled(environmentId: string, taskId: string, enabled: boolean): Promise<void> {
    await this.runInEnvironment(
      environmentId,
      request(WS_METHODS.scheduledTasksSetEnabled, { id: taskId, enabled } as never) as Effect.Effect<unknown, unknown, never>,
    );
  }

  async runScheduledTaskNow(environmentId: string, taskId: string): Promise<void> {
    await this.runInEnvironment(
      environmentId,
      request(WS_METHODS.scheduledTasksRunNow, { id: taskId } as never) as Effect.Effect<unknown, unknown, never>,
    );
  }

  async deleteScheduledTask(environmentId: string, taskId: string): Promise<void> {
    await this.runInEnvironment(
      environmentId,
      request(WS_METHODS.scheduledTasksDelete, { id: taskId } as never) as Effect.Effect<unknown, unknown, never>,
    );
  }

  async createScheduledTask(environmentId: string, input: CreateScheduledTaskInput): Promise<void> {
    const schedule =
      input.dailyTime && input.dailyTime.length > 0
        ? { type: "daily", time: input.dailyTime }
        : { type: "interval", everyMinutes: Math.max(5, input.intervalMinutes ?? 60) };
    await this.runInEnvironment(
      environmentId,
      request(WS_METHODS.scheduledTasksUpsert, {
        title: input.title.trim(),
        prompt: input.prompt.trim(),
        projectId: input.projectId,
        enabled: true,
        threadMode: input.threadMode ?? "new_thread",
        schedule,
      } as never) as Effect.Effect<unknown, unknown, never>,
    );
  }

  async listArchivedThreads(environmentId: string): Promise<ArchivedThreadView[]> {
    const raw = await this.runInEnvironment(
      environmentId,
      request(ORCHESTRATION_V2_WS_METHODS.getArchivedShellSnapshot, {} as never) as Effect.Effect<unknown, unknown, never>,
    );
    return projectArchivedThreads(raw);
  }

  async listPullRequests(environmentId: string, state: "open" | "closed" | "all" = "open"): Promise<PullRequestView[]> {
    const raw = await this.runInEnvironment(
      environmentId,
      request(WS_METHODS.pullRequestsList, { state, limit: 50 } as never) as Effect.Effect<unknown, unknown, never>,
    );
    return projectPullRequests(raw);
  }

  async listIssues(environmentId: string, state: "open" | "closed" | "all" = "open"): Promise<IssueView[]> {
    const raw = await this.runInEnvironment(
      environmentId,
      request(WS_METHODS.issuesList, { state, limit: 50 } as never) as Effect.Effect<unknown, unknown, never>,
    );
    return projectIssues(raw);
  }

  watchWorkflows(environmentId: string, callback: WorkflowsWatcher): Disposer {
    this.assertLive();
    let disposed = false;
    let pendingRaw: unknown = undefined;
    let hasPending = false;

    let appStateSub: { remove(): void } | undefined;
    try {
      appStateSub = getNativeHost().onAppStateChange((state) => {
        if (!disposed && state === "active" && hasPending) {
          const raw = pendingRaw;
          pendingRaw = undefined;
          hasPending = false;
          callback(projectWorkflows(raw));
        }
      });
    } catch {
      // host unavailable
    }

    const fiber = this.managed.runFork(
      Effect.gen(function* () {
        const registry = yield* EnvironmentRegistry.EnvironmentRegistry;
        const stream = subscribe(WS_METHODS.workflowsSubscribe, {} as never);
        yield* registry.run(
          environmentId as never,
          Stream.runForEach(stream, (update) =>
            Effect.sync(() => {
              if (disposed) return;
              if (isAppBackground()) {
                pendingRaw = update;
                hasPending = true;
                return;
              }
              callback(projectWorkflows(update));
            }),
          ) as Effect.Effect<void, unknown, never>,
        );
      }) as Effect.Effect<void, unknown, never>,
    );
    return () => {
      disposed = true;
      pendingRaw = undefined;
      hasPending = false;
      appStateSub?.remove();
      void this.managed.runPromise(Fiber.interrupt(fiber) as Effect.Effect<void, unknown, never>).catch(() => undefined);
    };
  }

  // ---- lifecycle ----

  async dispose(): Promise<void> {
    if (this.disposed) return;
    this.disposed = true;
    const scopes = Array.from(this.shellScopes.values());
    this.shellScopes.clear();
    this.shellStates.clear();
    for (const scope of scopes) {
      await this.managed.runPromise(Scope.close(scope, Exit.void) as Effect.Effect<void, unknown, never>).catch(() => undefined);
    }
    await this.managed.dispose();
  }
}
