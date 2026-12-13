/**
 * The HarmonyOS-facing runtime facade.
 *
 * `T3Runtime` wraps a `ManagedRuntime` built from the closed `layerConnection` graph and exposes a small,
 * Promise-based surface the ArkTS layer can call without ever touching an `Effect` type. Everything the
 * device needs in Phase 0 lives here: register a pairing, list/observe environments, and dispose.
 *
 * The first effect run forces the layer graph to build, so a missing native service surfaces here (and in
 * the Node smoke test) rather than deep inside a UI callback.
 */

import { ConnectionOnboarding, EnvironmentRegistry } from "@t3tools/client-runtime/connection";
import * as Effect from "effect/Effect";
import * as Fiber from "effect/Fiber";
import { ManagedRuntime } from "effect";
import * as Stream from "effect/Stream";
import * as SubscriptionRef from "effect/SubscriptionRef";
import { installGlobals } from "./globals.ts";
import { setNativeHost, type NativeHost } from "./nativeHost.ts";
import { layerConnection } from "./ohosHostLayer.ts";

/** A serializable, UI-friendly projection of one registered environment. */
export interface EnvironmentSummary {
  readonly environmentId: string;
  readonly label: string;
  readonly enabled: boolean;
}

export type EnvironmentsWatcher = (environments: readonly EnvironmentSummary[]) => void;

export interface Unsubscribe {
  (): void;
}

/** Input for {@link T3Runtime.registerPairing}; mirrors `PairingConnectionInput`. */
export interface PairingInput {
  readonly pairingUrl?: string;
  readonly host?: string;
  readonly pairingCode?: string;
}

/** The loose shape we read off a catalog entry; the real type lives in client-runtime. */
interface CatalogEntryLike {
  readonly enabled?: boolean;
  readonly label?: string;
  readonly profile?: { readonly label?: string };
}

function summarizeEntries(entries: ReadonlyMap<string, CatalogEntryLike>): EnvironmentSummary[] {
  const result: EnvironmentSummary[] = [];
  for (const [environmentId, entry] of entries) {
    result.push({
      environmentId,
      label: entry?.profile?.label ?? entry?.label ?? environmentId,
      enabled: entry?.enabled ?? true,
    });
  }
  return result;
}

const readEnvironments: Effect.Effect<readonly EnvironmentSummary[]> = Effect.gen(function* () {
  const registry = yield* EnvironmentRegistry.EnvironmentRegistry;
  const entries = yield* SubscriptionRef.get(registry.entries);
  return summarizeEntries(entries);
});

/** The long-lived connection runtime. Create exactly once per app process. */
export class T3Runtime {
  private readonly managed: ManagedRuntime<never, never>;

  private constructor(managed: ManagedRuntime<never, never>) {
    this.managed = managed;
  }

  /**
   * Register the native host, install the global shims, and build the connection runtime.
   * Throws if a host is already registered (one runtime per process).
   */
  static create(host: NativeHost): T3Runtime {
    setNativeHost(host);
    installGlobals();
    const managed = ManagedRuntime.make(layerConnection) as unknown as ManagedRuntime<never, never>;
    return new T3Runtime(managed);
  }

  /** Pair with a `t3` server from a pairing URL / host + code. Resolves with the new environment id. */
  registerPairing(input: PairingInput): Promise<string> {
    return this.managed.runPromise(
      Effect.gen(function* () {
        const onboarding = yield* ConnectionOnboarding.ConnectionOnboarding;
        return yield* onboarding.registerPairing(input);
      }),
    );
  }

  /** One-shot snapshot of every registered environment. Forces the layer graph to build on first call. */
  listEnvironments(): Promise<readonly EnvironmentSummary[]> {
    return this.managed.runPromise(readEnvironments);
  }

  /**
   * Invoke `callback` with the current environment list immediately, then again on every catalog change.
   * Returns an unsubscribe function.
   */
  watchEnvironments(callback: EnvironmentsWatcher): Unsubscribe {
    let disposed = false;
    const emit = () => {
      void this.managed
        .runPromise(readEnvironments)
        .then((list) => {
          if (!disposed) callback(list);
        })
        .catch(() => undefined);
    };
    // Emit the current snapshot right away, then follow catalog changes.
    emit();

    const program = Effect.gen(function* () {
      const registry = yield* EnvironmentRegistry.EnvironmentRegistry;
      yield* Stream.runForEach(SubscriptionRef.changes(registry.entries), () =>
        Effect.sync(() => {
          if (!disposed) emit();
        }),
      );
    });
    const fiber = this.managed.runFork(program);

    return () => {
      disposed = true;
      void this.managed.runPromise(Fiber.interrupt(fiber)).catch(() => undefined);
    };
  }

  /** Release every resource the layer graph acquired. Call when the UIAbility is destroyed. */
  async dispose(): Promise<void> {
    await this.managed.dispose();
  }
}
