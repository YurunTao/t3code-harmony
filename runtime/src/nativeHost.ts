/**
 * The native bridge contract between the bundled `@t3tools/client-runtime` JS kernel and the
 * HarmonyOS ArkTS host layer.
 *
 * The kernel never touches a HarmonyOS Kit directly. Every platform capability it needs — sockets,
 * HTTP, secure storage, file cache, crypto randomness/digest, network/app-state signals — is expressed
 * here as a plain interface. On a device the ArkTS layer supplies a real implementation backed by
 * `@kit.NetworkKit`, `@kit.RemoteCommunicationKit`, `@ohos.security.asset`, `@ohos.file.fs`, and
 * `@kit.CryptoArchitectureKit`. In the Node smoke test a stub implementation exercises the same code
 * paths, which is what makes the bundle verifiable off-device.
 *
 * All methods that cross into native code are asynchronous (Promise-based) because the HarmonyOS Kits
 * are async-first. The kernel wraps them with Effect's `tryPromise` / `fromPromise` at the call sites.
 */

/** Severity labels forwarded to the HarmonyOS hilog sink. */
export type NativeLogLevel = "debug" | "info" | "warn" | "error";

/** A socket state change reported by the connectivity listener. */
export type NativeNetworkStatus = "online" | "offline" | "unknown";

/** The transport family currently carrying traffic, so Wi-Fi → cellular can trigger a reconnect probe. */
export type NativeNetworkKind = "wifi" | "cellular" | "ethernet" | "other";

export interface NativeNetworkPath {
  readonly status: NativeNetworkStatus;
  readonly kind: NativeNetworkKind;
}

/** Foreground/background lifecycle state, mirroring the mobile runtime's `"active" | "background"`. */
export type NativeAppState = "active" | "background";

/** A header pair; order is preserved for signing-sensitive requests. */
export type NativeHeader = readonly [name: string, value: string];

export interface NativeHttpRequest {
  readonly url: string;
  readonly method: string;
  readonly headers: readonly NativeHeader[];
  /** Text body, when the request carries one. Mutually exclusive with `bodyBase64`. */
  readonly body?: string;
  /** Binary body (attachments), base64-encoded so it survives the ArkTS/JS boundary as a string. */
  readonly bodyBase64?: string;
  /** AbortSignal from the kernel, surfaced to `rcp` cancellation when present. */
  readonly signal?: AbortSignal;
}

export interface NativeHttpResponse {
  readonly status: number;
  readonly headers: readonly NativeHeader[];
  /** Decoded text body. Empty string when the response had no body. */
  readonly bodyText: string;
  /** Raw body bytes for binary responses; base64 so it crosses the boundary safely. */
  readonly bodyBase64?: string;
}

/**
 * A native WebSocket handle. Mirrors the listener shape `apps/mobile-nitro`'s `webSocketConnection.ts`
 * drives, so the ported `Connection` adapter works unchanged. `send` resolves once the native layer
 * has accepted the frame; `close` is fire-and-forget.
 */
export interface NativeSocketBridge {
  send(data: string | ArrayBuffer): Promise<void>;
  close(code?: number, reason?: string): void;
  addOnOpenedListener(listener: () => void): NativeSubscription;
  addOnMessageReceivedListener(listener: (data: string | ArrayBuffer) => void): NativeSubscription;
  addOnClosedListener(listener: (code: number, reason: string) => void): NativeSubscription;
  addOnErrorListener(listener: (message: string) => void): NativeSubscription;
}

export interface NativeSubscription {
  remove(): void;
}

/**
 * The full capability surface the kernel requires. Implementations must be safe to call from any
 * Effect fiber; the kernel serializes what needs ordering (e.g. catalog writes) with its own locks.
 */
export interface NativeHost {
  /** Structured log sink (hilog on device). */
  log(level: NativeLogLevel, message: string): void;

  // ---- Networking ----

  /** Single HTTP request/response via `rcp`. Supports cancellation through `request.signal`. */
  request(request: NativeHttpRequest): Promise<NativeHttpResponse>;

  /** Upload raw bytes from a local sandbox file path to a signed upload URL. Returns HTTP status code. */
  uploadLocalFile?(url: string, localPath: string, mimeType: string, sizeBytes: number): Promise<number>;

  /**
   * Open a WebSocket that can carry custom handshake headers (Authorization / DPoP). This is what
   * lets the kernel run with `directWebSocketHeaders: true` and skip the browser ticket exchange.
   */
  openWebSocket(url: string, headers: readonly NativeHeader[]): NativeSocketBridge;

  /** Current connectivity, read synchronously at layer construction and on wakeups. */
  currentNetworkPath(): NativeNetworkPath;

  /** Subscribe to connectivity/path changes. Returns a disposer. */
  onNetworkPathChange(listener: (path: NativeNetworkPath) => void): NativeSubscription;

  /** Current foreground/background state. */
  currentAppState(): NativeAppState;

  /** Subscribe to app-state changes. Returns a disposer. */
  onAppStateChange(listener: (state: NativeAppState) => void): NativeSubscription;

  /** Monotonic clock in milliseconds (since boot), for background-duration accounting. */
  monotonicNowMs(): number;

  // ---- Secure storage (AssetStore-backed; catalog + DPoP key) ----

  getSecureItem(key: string): Promise<string | undefined>;
  setSecureItem(key: string, value: string): Promise<void>;
  removeSecureItem(key: string): Promise<void>;

  // ---- File cache (el2 sandbox; shell/thread snapshots + query store) ----

  /** Read a cached file, or `undefined` when it does not exist. Paths are relative to the cache root. */
  readCacheFile(relativePath: string): Promise<string | undefined>;
  /** Atomically write a cached file (write `.tmp` then rename is the host's job). */
  writeCacheFile(relativePath: string, contents: string): Promise<void>;
  /** Remove one file or a whole subtree when `relativePath` ends without a trailing separator. */
  removeCacheFiles(relativePath: string): Promise<void>;
  /** Total bytes under a cache subdirectory, for the settings "clear cache" affordance. */
  cacheFilesSize(relativeDirectory: string): Promise<number>;

  // ---- Crypto ----

  /** Cryptographically secure random bytes (cryptoFramework). Synchronous on device. */
  randomBytes(length: number): Uint8Array;

  /**
   * The platform's spec-compliant `URL` / `URLSearchParams` constructors (from `@ohos.url`). The bundle
   * cannot import HarmonyOS modules itself, so the host injects them and `globals.ts` wires them up.
   */
  readonly url: {
    readonly URL: unknown;
    readonly URLSearchParams: unknown;
  };

  /**
   * Hash bytes with the named algorithm. Synchronous on device. `algorithm` is the effect `Digest`
   * algorithm name (e.g. `SHA-256`); the ArkTS host maps it to the cryptoFramework identifier.
   */
  digest(algorithm: string, data: Uint8Array): Uint8Array;

  /** Device descriptor reported to the server via `ClientPresentation`. */
  deviceInfo(): NativeDeviceInfo;

  /** Open an external URL in the system browser (used by T3 Connect Google/GitHub OAuth & PR links). */
  openExternalUrl?(url: string): Promise<void>;

  /** Copy plain text to the system clipboard (used by message/code copy buttons). */
  copyToClipboard?(text: string): Promise<void>;
}

export interface NativeDeviceInfo {
  /** Human label shown in the server's device list, e.g. "HUAWEI Mate 70". */
  readonly label: string;
  readonly deviceType: "mobile" | "tablet" | "desktop";
  readonly os: string;
  readonly osVersion: string;
  readonly surface: "mobile" | "desktop";
  readonly appVersion: string;
}

let host: NativeHost | undefined;

/**
 * Register the native host exactly once, before the kernel runtime is constructed. The ArkTS
 * `T3RuntimeFacade` calls this during `EntryAbility.onCreate`; the smoke test calls it with a stub.
 */
export function setNativeHost(next: NativeHost): void {
  if (host !== undefined) {
    throw new Error("Native host is already registered; setNativeHost may only be called once.");
  }
  host = next;
  // Back earlyPolyfills' globalThis.crypto.getRandomValues with the hardware CSPRNG once mounted.
  (globalThis as Record<string, unknown>)["__t3HostRandomBytes"] = (length: number): Uint8Array =>
    next.randomBytes(length);
}

/** Retrieve the registered host, throwing a clear error if the facade forgot to register it. */
export function getNativeHost(): NativeHost {
  if (host === undefined) {
    throw new Error(
      "Native host is not registered. Call setNativeHost(...) before creating the T3 runtime.",
    );
  }
  return host;
}

/** True when a host has been registered; lets the facade guard double-initialization. */
export function hasNativeHost(): boolean {
  return host !== undefined;
}
