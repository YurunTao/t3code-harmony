/**
 * Offline snapshot cache: a faithful port of `apps/mobile-nitro/src/connection/cache.ts` plus its
 * `queryCache.ts` helper, backed by the HarmonyOS `el2` sandbox file cache through the native host.
 *
 * The shell snapshot, each thread's detail snapshot, the server config, and PR/query lists are written
 * as files (one folder per environment) so a thread reopens instantly from its last snapshot while the
 * live subscription catches up. The mobile app's "wait until the list stops scrolling" yield is a no-op
 * here for Phase 0; the host's atomic write (tmp + rename) is the durability guarantee instead.
 */

import {
  ORCHESTRATION_CACHE_SCHEMA_VERSION,
  Persistence,
  decodeOrDiscardOrchestrationCache,
  decodeStoredThreadSnapshot,
  makeStoredShellSnapshotEncoder,
  makeStoredThreadSnapshotEncoder,
  makeThreadCacheWriteOrder,
  yieldToHostTimer,
} from "@t3tools/client-runtime/platform";
import { EnvironmentQueryStore } from "@t3tools/client-runtime/state/query-persistence";
import { decodeStoredShellSnapshot } from "@t3tools/client-runtime/state/shell";
import { EnvironmentId, ServerConfig, ServerProviders } from "@t3tools/contracts";
import * as Effect from "effect/Effect";
import * as Layer from "effect/Layer";
import * as Option from "effect/Option";
import * as Schema from "effect/Schema";
import { getNativeHost } from "./nativeHost.ts";

const MAX_MEMORY_QUERY_ENTRIES = 400;

/** Two independent 32-bit hashes so long JSON query keys map to short, safe filenames. */
export function hashQueryKey(key: string): string {
  let h1 = 0x811c9dc5;
  let h2 = 5381;
  for (let i = 0; i < key.length; i++) {
    const code = key.charCodeAt(i);
    h1 = Math.imul(h1 ^ code, 0x01000193) >>> 0;
    h2 = ((h2 << 5) + h2 + code) >>> 0;
  }
  return `${h1.toString(16).padStart(8, "0")}${h2.toString(16).padStart(8, "0")}`;
}

export const queryCachePath = (environmentId: EnvironmentId, key: string) =>
  `${encodeURIComponent(environmentId)}/queries/${hashQueryKey(key)}.json`;

const StoredQueryEntry = Schema.Struct({
  key: Schema.String,
  payload: Schema.String,
});
const decodeStoredQueryEntry = Schema.decodeUnknownOption(Schema.fromJsonString(StoredQueryEntry));
const encodeStoredQueryEntry = Schema.encodeSync(Schema.fromJsonString(StoredQueryEntry));

interface QueryStoreBackend {
  readonly readFile: (path: string) => Promise<string | undefined>;
  readonly writeFile: (path: string, contents: string) => Promise<void>;
  readonly waitUntilIdle?: Effect.Effect<void>;
  readonly maxEntries?: number;
}

/** Memory + disk backing for client-runtime's `EnvironmentQueryStore`. */
export function createEnvironmentQueryStore(backend: QueryStoreBackend) {
  const maxEntries = backend.maxEntries ?? MAX_MEMORY_QUERY_ENTRIES;
  const memory = new Map<string, string>();
  const generations = new Map<EnvironmentId, number>();

  const cacheKey = (environmentId: EnvironmentId, key: string) => `${environmentId}\0${key}`;
  const remember = (fullKey: string, payload: string) => {
    memory.delete(fullKey);
    memory.set(fullKey, payload);
    if (memory.size > maxEntries) {
      const oldest = memory.keys().next().value;
      if (oldest !== undefined) memory.delete(oldest);
    }
  };

  const clearEnvironment = (environmentId: EnvironmentId) => {
    generations.set(environmentId, (generations.get(environmentId) ?? 0) + 1);
    const prefix = `${environmentId}\0`;
    for (const key of memory.keys()) {
      if (key.startsWith(prefix)) memory.delete(key);
    }
  };

  const store = {
    load: Effect.fn("OhosQueryCache.load")(function* (environmentId: EnvironmentId, key: string) {
      const fullKey = cacheKey(environmentId, key);
      const cached = memory.get(fullKey);
      if (cached !== undefined) {
        remember(fullKey, cached);
        return Option.some(cached);
      }
      const generation = generations.get(environmentId) ?? 0;
      const raw = yield* Effect.tryPromise({
        try: () => backend.readFile(queryCachePath(environmentId, key)),
        catch: () => undefined,
      }).pipe(Effect.orElseSucceed(() => undefined));
      if (raw === undefined) return Option.none<string>();
      const decoded = decodeStoredQueryEntry(raw);
      if (Option.isNone(decoded) || decoded.value.key !== key) return Option.none<string>();
      if ((generations.get(environmentId) ?? 0) === generation) {
        remember(fullKey, decoded.value.payload);
      }
      return Option.some(decoded.value.payload);
    }),
    save: Effect.fn("OhosQueryCache.save")(function* (
      environmentId: EnvironmentId,
      key: string,
      payload: string,
    ) {
      const fullKey = cacheKey(environmentId, key);
      const generation = generations.get(environmentId) ?? 0;
      remember(fullKey, payload);
      if (backend.waitUntilIdle !== undefined) yield* backend.waitUntilIdle;
      if ((generations.get(environmentId) ?? 0) !== generation || memory.get(fullKey) !== payload) {
        return;
      }
      yield* Effect.tryPromise({
        try: () =>
          backend.writeFile(queryCachePath(environmentId, key), encodeStoredQueryEntry({ key, payload })),
        catch: () => undefined,
      }).pipe(Effect.ignore);
    }),
  };

  return { store, clearEnvironment };
}

// Phase 0 has no scroll-idle coordination; the host's atomic write provides durability.
const waitUntilScrollIdle: Effect.Effect<void> = Effect.void;
const yieldToScrollIdle = yieldToHostTimer.pipe(Effect.andThen(waitUntilScrollIdle));

type Operation = Persistence.ConnectionPersistenceError["operation"];

const persistenceError =
  (operation: Operation) =>
  (cause: unknown): Persistence.ConnectionPersistenceError =>
    new Persistence.ConnectionPersistenceError({
      operation,
      message: `Could not ${operation.replaceAll("-", " ")}: ${String(cause)}`,
    });

const StoredServerConfig = Schema.Struct({
  schemaVersion: Schema.Literal(1),
  environmentId: EnvironmentId,
  config: ServerConfig,
});
const decodeStoredServerConfig = Schema.decodeUnknownEffect(Schema.fromJsonString(StoredServerConfig));
const encodeProvider = Schema.encodeEffect(ServerProviders);
type EncodedProviders = typeof ServerProviders.Encoded;
const encodeServerConfigEnvelope = Schema.encodeEffect(
  Schema.fromJsonString(
    StoredServerConfig.mapFields((fields) => ({
      ...fields,
      config: fields.config.mapFields((config) => ({
        ...config,
        providers: Schema.Array(Schema.Unknown),
      })),
    })),
  ),
);

function makeStoredServerConfigEncoder() {
  const encodedProviders = new WeakMap<ServerProviders[number], EncodedProviders>();
  return Effect.fnUntraced(function* (stored: typeof StoredServerConfig.Type) {
    const providers: Array<EncodedProviders[number]> = [];
    for (const provider of stored.config.providers) {
      let encoded = encodedProviders.get(provider);
      if (encoded === undefined) {
        yield* yieldToScrollIdle;
        encoded = yield* encodeProvider([provider]);
        encodedProviders.set(provider, encoded);
      }
      providers.push(...encoded);
    }
    yield* yieldToScrollIdle;
    return yield* encodeServerConfigEnvelope({
      ...stored,
      config: { ...stored.config, providers },
    });
  });
}

/** Files under the app's cache directory, one folder per environment. */
const paths = {
  environment: (environmentId: EnvironmentId) => encodeURIComponent(environmentId),
  shell: (environmentId: EnvironmentId) => `${paths.environment(environmentId)}/shell.json`,
  serverConfig: (environmentId: EnvironmentId) =>
    `${paths.environment(environmentId)}/server-config.json`,
  thread: (environmentId: EnvironmentId, threadId: string) =>
    `${paths.environment(environmentId)}/threads/${encodeURIComponent(threadId)}.json`,
};

const sharedQueryStore = createEnvironmentQueryStore({
  readFile: (path) => getNativeHost().readCacheFile(path),
  writeFile: (path, contents) => getNativeHost().writeCacheFile(path, contents),
  waitUntilIdle: waitUntilScrollIdle,
});

/** The `EnvironmentQueryStore` layer (PR lists, details, diffs, stats, activity). */
export const ohosQueryStoreLayer: Layer.Layer<EnvironmentQueryStore> = Layer.succeed(
  EnvironmentQueryStore,
  sharedQueryStore.store,
);

/** Bytes the environment's cached files take on disk; 0 when it has none or the read fails. */
export const environmentCacheSize = (environmentId: EnvironmentId): Promise<number> =>
  getNativeHost()
    .cacheFilesSize(paths.environment(environmentId))
    .catch(() => 0);

const read = (path: string, operation: Operation) =>
  Effect.tryPromise({
    try: () => getNativeHost().readCacheFile(path),
    catch: persistenceError(operation),
  });
const write = (path: string, contents: string, operation: Operation) =>
  Effect.tryPromise({
    try: () => getNativeHost().writeCacheFile(path, contents),
    catch: persistenceError(operation),
  });
const remove = (path: string, operation: Operation) =>
  Effect.tryPromise({
    try: () => getNativeHost().removeCacheFiles(path),
    catch: persistenceError(operation),
  });

/** Decodes a cached record, dropping the file when it no longer decodes (an older schema). */
const loadRecord = <A, B, E>(input: {
  readonly path: string;
  readonly operation: Operation;
  readonly decode: (raw: string) => Effect.Effect<A, E>;
  readonly select: (value: A) => Option.Option<B>;
}) =>
  read(input.path, input.operation).pipe(
    Effect.flatMap((raw) =>
      raw === undefined
        ? Effect.succeedNone
        : decodeOrDiscardOrchestrationCache(
            input.decode(raw).pipe(Effect.map(input.select)),
            remove(input.path, input.operation),
          ),
    ),
  );

/**
 * The shell, each thread's snapshot and the server config, as files. A thread opens from its cached
 * snapshot while the subscription catches up.
 */
export const ohosCacheLayer: Layer.Layer<Persistence.EnvironmentCacheStore> = Layer.sync(
  Persistence.EnvironmentCacheStore,
  () => {
    const encodeShell = makeStoredShellSnapshotEncoder({
      rowsPerChunk: 8,
      yieldToHost: yieldToScrollIdle,
    });
    const encodeStoredServerConfig = makeStoredServerConfigEncoder();
    const encodeThread = makeStoredThreadSnapshotEncoder({ format: "compact" });
    const threadWriteOrder = makeThreadCacheWriteOrder();
    return Persistence.EnvironmentCacheStore.of({
      loadShell: Effect.fn("OhosCache.loadShell")((environmentId) =>
        loadRecord({
          path: paths.shell(environmentId),
          operation: "load-shell",
          decode: decodeStoredShellSnapshot,
          select: (stored) =>
            stored.environmentId === environmentId
              ? Option.some(
                  stored.origin === undefined ? stored.snapshot : { ...stored.snapshot, origin: stored.origin },
                )
              : Option.none(),
        }),
      ),
      saveShell: Effect.fn("OhosCache.saveShell")(function* (environmentId, snapshot, origin) {
        yield* waitUntilScrollIdle;
        const encoded = yield* encodeShell({
          schemaVersion: ORCHESTRATION_CACHE_SCHEMA_VERSION,
          environmentId,
          snapshot,
          ...(origin === undefined ? {} : { origin }),
        }).pipe(Effect.mapError(persistenceError("save-shell")));
        yield* write(paths.shell(environmentId), encoded, "save-shell");
      }),
      loadThread: Effect.fn("OhosCache.loadThread")((environmentId, threadId) =>
        loadRecord({
          path: paths.thread(environmentId, threadId),
          operation: "load-thread",
          decode: decodeStoredThreadSnapshot,
          select: (stored) =>
            stored.environmentId === environmentId && stored.threadId === threadId
              ? Option.some(stored.snapshot)
              : Option.none(),
        }),
      ),
      saveThread: Effect.fn("OhosCache.saveThread")(function* (environmentId, snapshot) {
        const threadId = snapshot.projection.thread.id;
        const isLatest = threadWriteOrder.beginSave(environmentId, threadId);
        yield* waitUntilScrollIdle;
        if (!isLatest()) return;
        const encoded = yield* encodeThread({ environmentId, threadId, snapshot }).pipe(
          Effect.mapError(persistenceError("save-thread")),
        );
        if (!isLatest()) return;
        const path = paths.thread(environmentId, threadId);
        yield* Option.match(encoded, {
          onNone: () => remove(path, "save-thread"),
          onSome: (payload) => write(path, payload, "save-thread"),
        });
      }),
      removeThread: Effect.fn("OhosCache.removeThread")((environmentId, threadId) => {
        threadWriteOrder.removeThread(environmentId, threadId);
        return remove(paths.thread(environmentId, threadId), "remove-thread");
      }),
      loadServerConfig: Effect.fn("OhosCache.loadServerConfig")((environmentId) =>
        loadRecord({
          path: paths.serverConfig(environmentId),
          operation: "load-server-config",
          decode: decodeStoredServerConfig,
          select: (stored) =>
            stored.environmentId === environmentId ? Option.some(stored.config) : Option.none(),
        }),
      ),
      saveServerConfig: Effect.fn("OhosCache.saveServerConfig")(function* (environmentId, config) {
        yield* waitUntilScrollIdle;
        const encoded = yield* encodeStoredServerConfig({
          schemaVersion: 1,
          environmentId,
          config,
        }).pipe(Effect.mapError(persistenceError("save-server-config")));
        yield* write(paths.serverConfig(environmentId), encoded, "save-server-config");
      }),
      // Phase 0 has no git UI, so refs are never cached.
      loadVcsRefs: Effect.fn("OhosCache.loadVcsRefs")(() => Effect.succeedNone),
      saveVcsRefs: Effect.fn("OhosCache.saveVcsRefs")(() => Effect.void),
      removeVcsRefs: Effect.fn("OhosCache.removeVcsRefs")(() => Effect.void),
      clearVcsRefs: Effect.fn("OhosCache.clearVcsRefs")(() => Effect.void),
      clear: Effect.fn("OhosCache.clear")((environmentId) => {
        sharedQueryStore.clearEnvironment(environmentId);
        return remove(paths.environment(environmentId), "clear-environment");
      }),
    });
  },
);
