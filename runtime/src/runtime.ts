/**
 * The HarmonyOS runtime facade — the only surface the ArkTS layer touches.
 *
 * A `ManagedRuntime` owns the `Connection.layerWithOptions` graph (built in `ohosHostLayer.ts`); this
 * class exposes it as Promise/callback APIs over plain JSON, so Effect types never cross into ArkUI.
 *
 * Design notes:
 *  - **Shell (session list)** runs `makeEnvironmentShellState` inside the registry's per-environment
 *    service scope, which persists for the runtime's lifetime, so the returned `SubscriptionRef` keeps
 *    syncing live and `watchShell` pushes on every authoritative snapshot.
 *  - **Commands** (send/stop/create/approve/…) dispatch through `registry.run(environmentId, …)`, which
 *    supplies the environment-scoped supervisor + RPC session the command effects require.
 *  - **Thread snapshots** load through the supervisor's `prepared` connection. True incremental WS
 *    streaming is a Phase 1 refinement; `watchThreadSnapshot` polls as a functional placeholder.
 *  - Snapshots are returned as JSON strings; ArkUI parses them into its own typed models, keeping this
 *    facade free of deep contract-shape coupling.
 */

import {
  ConnectionOnboarding,
  EnvironmentRegistry,
  EnvironmentSupervisor,
} from "@t3tools/client-runtime/connection";
import * as operations from "@t3tools/client-runtime/operations";
import { ManagedRelay } from "@t3tools/client-runtime/relay";
import { makeEnvironmentShellState, type EnvironmentShellState } from "@t3tools/client-runtime/state/shell";
import { BoundedThreadSnapshotLoader } from "@t3tools/client-runtime/state/threads";
import { MessageId } from "@t3tools/contracts";
import * as Effect from "effect/Effect";
import * as Fiber from "effect/Fiber";
import { ManagedRuntime } from "effect";
import * as Option from "effect/Option";
import * as Stream from "effect/Stream";
import * as SubscriptionRef from "effect/SubscriptionRef";
import { installGlobals } from "./globals.ts";
import { setNativeHost, type NativeHost } from "./nativeHost.ts";
import { layerConnection } from "./ohosHostLayer.ts";

// ---- Plain result shapes handed to ArkUI ----

/** One registered environment, as shown on the home screen. */
export interface EnvironmentSummary {
  readonly environmentId: string;
  readonly label: string;
  readonly enabled: boolean;
}

export interface PairingInput {
  readonly pairingUrl?: string;
  readonly host?: string;
  readonly pairingCode?: string;
}

/** A serialized shell snapshot (projects + thread rows) for one environment. */
export interface ShellSnapshot {
  readonly environmentId: string;
  /** `"empty" | "cached" | "synchronizing" | "live"` */
  readonly status: string;
  readonly generation: number;
  /** JSON of `OrchestrationV2ShellSnapshot`, or `null` when nothing is cached yet. */
  readonly snapshotJson: string | null;
  readonly error: string | null;
}

/** A serialized bounded thread snapshot (the chat timeline's source). */
export interface ThreadSnapshot {
  readonly threadId: string;
  readonly snapshotJson: string;
}

export type EnvironmentsWatcher = (environments: readonly EnvironmentSummary[]) => void;
export type ShellWatcher = (snapshot: ShellSnapshot) => void;
export type ThreadWatcher = (snapshot: ThreadSnapshot) => void;
export type Disposer = () => void;

/** Loose options for `sendMessage`; forwarded to the `message.dispatch` command. */
export interface SendMessageOptions {
  readonly attachments?: readonly unknown[];
  readonly modelSelection?: unknown;
  readonly runtimeMode?: unknown;
  readonly interactionMode?: unknown;
  readonly dispatchMode?: unknown;
  readonly context?: unknown;
}

function safeStringify(value: unknown): string | null {
  try {
    return JSON.stringify(value);
  } catch {
    return null;
  }
}

function newMessageId(): string {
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

export class T3Runtime {
  private readonly managed: ManagedRuntime<never, never>;
  private readonly shellStates = new Map<string, SubscriptionRef.SubscriptionRef<EnvironmentShellState>>();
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

  /** Run an effect that requires the environment-scoped supervisor + RPC session. */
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
    const state = (await this.managed.runPromise(
      Effect.gen(function* () {
        const registry = yield* EnvironmentRegistry.EnvironmentRegistry;
        return yield* registry.run(environmentId as never, makeEnvironmentShellState());
      }) as Effect.Effect<SubscriptionRef.SubscriptionRef<EnvironmentShellState>, unknown, never>,
    )) as SubscriptionRef.SubscriptionRef<EnvironmentShellState>;
    this.shellStates.set(environmentId, state);
    return state;
  }

  // ---- environments (pairing + catalog) ----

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
        for (const [environmentId, entry] of entries as Map<string, { enabled?: boolean }>) {
          result.push({ environmentId, label: environmentId, enabled: entry?.enabled ?? true });
        }
        return result;
      }) as Effect.Effect<readonly EnvironmentSummary[], unknown, never>,
    );
  }

  watchEnvironments(callback: EnvironmentsWatcher): Disposer {
    this.assertLive();
    let disposed = false;
    let fiber: Fiber.RuntimeFiber<void, unknown> | undefined;
    const push = async (): Promise<void> => {
      const list = await this.listEnvironments().catch(() => [] as readonly EnvironmentSummary[]);
      if (!disposed) callback(list);
    };
    void push();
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
      if (fiber !== undefined) {
        void this.managed.runPromise(Fiber.interrupt(fiber) as Effect.Effect<void, unknown, never>).catch(() => undefined);
      }
    };
  }

  removeEnvironment(environmentId: string): Promise<void> {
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
    void start();
    return () => {
      disposed = true;
      if (fiber !== undefined) {
        void this.managed.runPromise(Fiber.interrupt(fiber) as Effect.Effect<void, unknown, never>).catch(() => undefined);
      }
    };
  }

  // ---- thread snapshots ----

  async getThreadSnapshot(environmentId: string, threadId: string): Promise<ThreadSnapshot | null> {
    this.assertLive();
    return this.runInEnvironment(
      environmentId,
      Effect.gen(function* () {
        const supervisor = yield* EnvironmentSupervisor.EnvironmentSupervisor;
        const prepared = yield* SubscriptionRef.get(supervisor.prepared);
        if (Option.isNone(prepared)) return null;
        const signer = yield* Effect.serviceOption(ManagedRelay.ManagedRelayDpopSigner);
        // `remoteAuthorization` lives inside client-runtime and is only needed for relay/DPoP-authenticated
        // environments; direct-pairing environments authenticate through their own session. Phase 3 (T3
        // Connect) will thread it through once the service is reachable from outside the package.
        const snapshot = yield* BoundedThreadSnapshotLoader.fetchEnvironmentBoundedThreadSnapshot({
          prepared: prepared.value,
          threadId: threadId as never,
          signer,
        });
        return { threadId, snapshotJson: safeStringify(snapshot) ?? "{}" };
      }) as Effect.Effect<ThreadSnapshot | null, unknown, never>,
    );
  }

  /**
   * Functional placeholder for the live chat timeline: re-fetches the bounded snapshot on an interval.
   * Incremental WebSocket streaming (the 120Hz path) is a Phase 1 refinement layered on the shell's
   * event pipeline; this keeps the UI functional in the meantime.
   */
  watchThreadSnapshot(
    environmentId: string,
    threadId: string,
    callback: ThreadWatcher,
    pollMs = 1500,
  ): Disposer {
    this.assertLive();
    let disposed = false;
    const poll = async (): Promise<void> => {
      const snapshot = await this.getThreadSnapshot(environmentId, threadId).catch(() => null);
      if (!disposed && snapshot !== null) callback(snapshot);
    };
    void poll();
    const timer = setInterval(() => {
      if (!disposed) void poll();
    }, pollMs);
    return () => {
      disposed = true;
      clearInterval(timer);
    };
  }

  // ---- commands ----

  sendMessage(environmentId: string, threadId: string, text: string, options: SendMessageOptions = {}): Promise<void> {
    const input = {
      ...(options as Record<string, unknown>),
      threadId,
      message: {
        messageId: MessageId.make(newMessageId()),
        role: "user",
        text,
        attachments: options.attachments ?? [],
        ...(options.context === undefined ? {} : { context: options.context }),
      },
    };
    return this.runInEnvironment(environmentId, operations.startThreadTurn(input as never) as Effect.Effect<void, unknown, never>);
  }

  stopThread(environmentId: string, threadId: string, runId?: string): Promise<void> {
    return this.runInEnvironment(
      environmentId,
      operations.interruptThreadTurn({
        threadId,
        ...(runId === undefined ? {} : { runId }),
      } as never) as Effect.Effect<void, unknown, never>,
    );
  }

  createThread(environmentId: string, input: Record<string, unknown>): Promise<void> {
    return this.runInEnvironment(environmentId, operations.createThread(input as never) as Effect.Effect<void, unknown, never>);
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

  deleteThread(environmentId: string, threadId: string): Promise<void> {
    return this.runInEnvironment(environmentId, operations.deleteThread({ threadId } as never) as Effect.Effect<void, unknown, never>);
  }

  pinThread(environmentId: string, threadId: string, pinned: boolean): Promise<void> {
    const command = pinned ? operations.pinThread : operations.unpinThread;
    return this.runInEnvironment(environmentId, command({ threadId } as never) as Effect.Effect<void, unknown, never>);
  }

  archiveThread(environmentId: string, threadId: string): Promise<void> {
    return this.runInEnvironment(environmentId, operations.archiveThread({ threadId } as never) as Effect.Effect<void, unknown, never>);
  }

  settleThread(environmentId: string, threadId: string): Promise<void> {
    return this.runInEnvironment(environmentId, operations.settleThread({ threadId } as never) as Effect.Effect<void, unknown, never>);
  }

  // ---- lifecycle ----

  async dispose(): Promise<void> {
    if (this.disposed) return;
    this.disposed = true;
    this.shellStates.clear();
    await this.managed.dispose();
  }
}
