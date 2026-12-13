/**
 * HarmonyOS native host — the on-device implementation of the `NativeHost` contract the bundled runtime
 * consumes. Every method maps a runtime need onto a HarmonyOS kit.
 *
 * Contract fidelity is what matters for the skeleton; a few kit call shapes (rcp/assetStore/connection
 * event details) are marked `TODO(Gate 0)` because they must be confirmed against the target SDK on a
 * device or emulator. Phase 0 uses the stable `@ohos.net.http` for requests and a polling net watcher;
 * the planned `rcp` streaming/cancellation and event-driven network changes are noted inline.
 */

import { hilog } from "@kit.PerformanceAnalysisKit";
import { http, webSocket, connection, BearerTypes } from "@kit.NetworkKit";
import { assetStore } from "@kit.AssetStoreKit";
import { fileIo as fs } from "@kit.CoreFileKit";
import { cryptoFramework } from "@kit.CryptoArchitectureKit";
import { url as urlKit } from "@kit.ArkTS";
import { deviceInfo, systemDateTime } from "@kit.BasicServicesKit";
import {
  type NativeHost,
  type NativeSocketBridge,
  type NativeSubscription,
  type NativeHttpRequest,
  type NativeHttpResponse,
  type NativeNetworkPath,
  type NativeDeviceInfo,
  type NativeHeader,
} from "../js/t3runtime.js";
import { AppStateManager } from "./AppStateManager.ets";

const LOG_DOMAIN = 0x5433; // "T3"
const LOG_TAG = "T3Runtime";
const NET_POLL_INTERVAL_MS = 3000;

/** Maps a WebSocket onto the listener-based bridge the runtime's ported `Connection` drives. */
class WebSocketBridge implements NativeSocketBridge {
  private readonly socket: webSocket.WebSocket;
  private closed = false;

  constructor(socket: webSocket.WebSocket) {
    this.socket = socket;
  }

  async send(data: string | ArrayBuffer): Promise<void> {
    if (this.closed) {
      return;
    }
    this.socket.send(data);
  }

  close(code?: number, reason?: string): void {
    if (this.closed) {
      return;
    }
    this.closed = true;
    try {
      this.socket.close(code ?? 1000, reason ?? "");
    } catch {
      // already tearing down
    }
  }

  addOnOpenedListener(listener: () => void): NativeSubscription {
    const wrapped = (): void => listener();
    this.socket.on("open", wrapped);
    return this.subscriptionFor("open", wrapped);
  }

  addOnMessageReceivedListener(listener: (data: string | ArrayBuffer) => void): NativeSubscription {
    const wrapped = (value: string | ArrayBuffer): void => listener(value);
    this.socket.on("message", wrapped);
    return this.subscriptionFor("message", wrapped);
  }

  addOnClosedListener(listener: (code: number, reason: string) => void): NativeSubscription {
    const wrapped = (value: webSocket.CloseEvent | number): void => {
      if (typeof value === "number") {
        listener(value, "");
      } else {
        listener(value.code ?? 1005, value.reason ?? "");
      }
    };
    this.socket.on("close", wrapped);
    return this.subscriptionFor("close", wrapped);
  }

  addOnErrorListener(listener: (message: string) => void): NativeSubscription {
    const wrapped = (value: Error): void => listener(value?.message ?? String(value));
    this.socket.on("error", wrapped);
    return this.subscriptionFor("error", wrapped);
  }

  private subscriptionFor(event: string, handler: Object): NativeSubscription {
    return {
      remove: (): void => {
        try {
          this.socket.off(event, handler as Object);
        } catch {
          // socket already gone
        }
      },
    };
  }
}

export class HarmonyNativeHost implements NativeHost {
  private readonly cacheRoot: string;
  private netPollTimer: number | undefined = -1;
  private lastNetPath: NativeNetworkPath = { status: "unknown", kind: "other" };
  private netListeners: ((path: NativeNetworkPath) => void)[] = [];
  private appListeners: ((state: "active" | "background") => void)[] = [];

  constructor(cacheRoot: string) {
    this.cacheRoot = cacheRoot;
  }

  // ---- logging ----

  log(level: "debug" | "info" | "warn" | "error", message: string): void {
    const text = "%{public}s";
    if (level === "error") {
      hilog.error(LOG_DOMAIN, LOG_TAG, text, message);
    } else if (level === "warn") {
      hilog.warn(LOG_DOMAIN, LOG_TAG, text, message);
    } else if (level === "debug") {
      hilog.debug(LOG_DOMAIN, LOG_TAG, text, message);
    } else {
      hilog.info(LOG_DOMAIN, LOG_TAG, text, message);
    }
  }

  // ---- HTTP (Phase 0: stable @ohos.net.http; rcp streaming/cancellation is a planned upgrade) ----

  async request(request: NativeHttpRequest): Promise<NativeHttpResponse> {
    const httpRequest = http.createHttp();
    try {
      const method = this.toHttpMethod(request.method);
      const header: Record<string, string> = {};
      for (const [name, value] of request.headers) {
        header[name] = value;
      }
      const options: http.HttpRequestOptions = {
        method,
        header,
        connectTimeout: 15000,
        readTimeout: 30000,
      };
      if (request.bodyBase64 !== undefined) {
        options.extraData = base64ToArrayBuffer(request.bodyBase64);
      } else if (request.body !== undefined) {
        options.extraData = request.body;
      }
      const response = await httpRequest.request(request.url, options);
      const headers: NativeHeader[] = [];
      const rawHeaders = response.headers as Record<string, string | string[]>;
      for (const key of Object.keys(rawHeaders)) {
        const value = rawHeaders[key];
        headers.push([key, Array.isArray(value) ? value.join(", ") : String(value)]);
      }
      const body = response.result;
      return {
        status: response.responseCode,
        headers,
        bodyText: typeof body === "string" ? body : "",
        bodyBase64: typeof body === "string" ? undefined : arrayBufferToBase64(body),
      };
    } finally {
      httpRequest.destroy();
    }
  }

  private toHttpMethod(method: string): http.RequestMethod {
    switch (method.toUpperCase()) {
      case "POST":
        return http.RequestMethod.POST;
      case "PUT":
        return http.RequestMethod.PUT;
      case "DELETE":
        return http.RequestMethod.DELETE;
      case "PATCH":
        return http.RequestMethod.PATCH;
      case "HEAD":
        return http.RequestMethod.HEAD;
      case "OPTIONS":
        return http.RequestMethod.OPTIONS;
      default:
        return http.RequestMethod.GET;
    }
  }

  // ---- WebSocket (handshake headers ride natively → directWebSocketHeaders: true) ----

  openWebSocket(url: string, headers: readonly NativeHeader[]): NativeSocketBridge {
    const socket = webSocket.createWebSocket();
    const header: Record<string, string> = {};
    for (const [name, value] of headers) {
      header[name] = value;
    }
    // connect() resolves once the handshake completes; failures surface via the error event.
    socket.connect(url, { header, protocols: [] }).catch((error: Error) => {
      this.log("error", `WebSocket connect failed: ${error.message}`);
    });
    return new WebSocketBridge(socket);
  }

  // ---- Network status (Phase 0: polling watcher; event-driven is a planned upgrade) ----

  currentNetworkPath(): NativeNetworkPath {
    return this.readNetPath();
  }

  onNetworkPathChange(listener: (path: NativeNetworkPath) => void): NativeSubscription {
    this.netListeners.push(listener);
    this.ensureNetPolling();
    return {
      remove: (): void => {
        const index = this.netListeners.indexOf(listener);
        if (index >= 0) {
          this.netListeners.splice(index, 1);
        }
        if (this.netListeners.length === 0) {
          this.stopNetPolling();
        }
      },
    };
  }

  private ensureNetPolling(): void {
    if (this.netPollTimer >= 0) {
      return;
    }
    this.lastNetPath = this.readNetPath();
    this.netPollTimer = setInterval(() => {
      const next = this.readNetPath();
      if (next.status !== this.lastNetPath.status || next.kind !== this.lastNetPath.kind) {
        this.lastNetPath = next;
        for (const listener of this.netListeners) {
          listener(next);
        }
      }
    }, NET_POLL_INTERVAL_MS);
  }

  private stopNetPolling(): void {
    if (this.netPollTimer >= 0) {
      clearInterval(this.netPollTimer);
      this.netPollTimer = -1;
    }
  }

  private readNetPath(): NativeNetworkPath {
    // TODO(Gate 0): confirm getNetCapabilities shape on the target SDK.
    try {
      const caps = connection.getNetCapabilities();
      if (caps === undefined) {
        return { status: "offline", kind: "other" };
      }
      const bearers = caps.bearerTypes ?? [];
      let kind: NativeNetworkPath["kind"] = "other";
      if (bearers.includes(BearerTypes.BEARER_WIFI)) {
        kind = "wifi";
      } else if (bearers.includes(BearerTypes.BEARER_MOBILE) || bearers.includes(BearerTypes.BEARER_CELLULAR)) {
        kind = "cellular";
      } else if (bearers.includes(BearerTypes.BEARER_ETHERNET)) {
        kind = "ethernet";
      }
      const up = (caps.linkUpBands ?? []).length > 0 || (caps.linkDownBands ?? []).length > 0;
      return { status: up ? "online" : "offline", kind };
    } catch {
      return { status: "unknown", kind: "other" };
    }
  }

  // ---- App state (driven by EntryAbility through AppStateManager) ----

  currentAppState(): "active" | "background" {
    return AppStateManager.current();
  }

  onAppStateChange(listener: (state: "active" | "background") => void): NativeSubscription {
    this.appListeners.push(listener);
    const unsubscribe = AppStateManager.subscribe(listener);
    return {
      remove: (): void => {
        unsubscribe();
        const index = this.appListeners.indexOf(listener);
        if (index >= 0) {
          this.appListeners.splice(index, 1);
        }
      },
    };
  }

  monotonicNowMs(): number {
    try {
      // getUptimeSync returns nanoseconds since boot; prefer it over the wall clock.
      const nanos = systemDateTime.getUptimeSync(systemDateTime.TimeType.STARTUP);
      return Math.floor(nanos / 1_000_000);
    } catch {
      return Date.now();
    }
  }

  // ---- Secure storage (AssetStore; AES-file-for-large-catalog is a planned hardening step) ----

  async getSecureItem(key: string): Promise<string | undefined> {
    // TODO(Gate 0): confirm assetStore.get promise shape + accessibility options on target SDK.
    try {
      const value = await assetStore.get(key);
      return value ?? undefined;
    } catch {
      return undefined;
    }
  }

  async setSecureItem(key: string, value: string): Promise<void> {
    await assetStore.put(key, value);
  }

  async removeSecureItem(key: string): Promise<void> {
    try {
      await assetStore.delete(key);
    } catch {
      // best effort
    }
  }

  // ---- File cache (el2 sandbox; atomic write via tmp + rename) ----

  async readCacheFile(relativePath: string): Promise<string | undefined> {
    const absolute = this.resolve(relativePath);
    if (!fs.accessSync(absolute)) {
      return undefined;
    }
    const file = fs.openSync(absolute, fs.OpenMode.READ_ONLY);
    try {
      const stat = fs.statSync(absolute);
      const buffer = new ArrayBuffer(stat.size);
      fs.readSync(file.fd, buffer);
      const bytes = new Uint8Array(buffer);
      return new TextDecoder().decode(bytes);
    } finally {
      fs.closeSync(file);
    }
  }

  async writeCacheFile(relativePath: string, contents: string): Promise<void> {
    const absolute = this.resolve(relativePath);
    this.ensureDir(dirname(absolute));
    const tmp = `${absolute}.tmp`;
    const file = fs.openSync(tmp, fs.OpenMode.READ_WRITE | fs.OpenMode.CREATE | fs.OpenMode.TRUNC);
    try {
      const bytes = new TextEncoder().encode(contents);
      fs.writeSync(file.fd, bytes);
    } finally {
      fs.closeSync(file);
    }
    fs.moveFileSync(tmp, absolute, 0);
  }

  async removeCacheFiles(relativePath: string): Promise<void> {
    const absolute = this.resolve(relativePath);
    try {
      const stat = fs.statSync(absolute);
      if (stat.isDirectory()) {
        fs.rmdirSync(absolute);
      } else {
        fs.unlinkSync(absolute);
      }
    } catch {
      // missing is fine
    }
  }

  async cacheFilesSize(relativeDirectory: string): Promise<number> {
    const absolute = this.resolve(relativeDirectory);
    try {
      return this.directorySize(absolute);
    } catch {
      return 0;
    }
  }

  private directorySize(absolute: string): number {
    let total = 0;
    const entries = fs.listFileSync(absolute);
    for (const entry of entries) {
      const child = `${absolute}/${entry.name}`;
      const stat = fs.statSync(child);
      if (stat.isDirectory()) {
        total += this.directorySize(child);
      } else {
        total += stat.size;
      }
    }
    return total;
  }

  private resolve(relativePath: string): string {
    const cleaned = relativePath.replace(/^\/+/, "");
    return `${this.cacheRoot}/${cleaned}`;
  }

  private ensureDir(path: string): void {
    if (!fs.accessSync(path)) {
      fs.mkdirSync(path, true);
    }
  }

  // ---- Crypto ----

  randomBytes(length: number): Uint8Array {
    const random = cryptoFramework.createRandom();
    const blob = random.generateRandomSync(length);
    return blob.data;
  }

  digest(algorithm: string, data: Uint8Array): Uint8Array {
    // cryptoFramework names have no dash: "SHA-256" → "SHA256".
    const name = algorithm.toUpperCase().replace("-", "");
    const digest = cryptoFramework.createMessageDigest(name);
    digest.update({ data });
    const blob = digest.digest();
    return blob.data;
  }

  // ---- Platform URL constructors + device identity ----

  readonly url: { readonly URL: unknown; readonly URLSearchParams: unknown } = {
    URL: urlKit.URL,
    URLSearchParams: urlKit.URLSearchParams,
  };

  deviceInfo(): NativeDeviceInfo {
    // TODO(Gate 0): map deviceInfo.deviceType onto the runtime's mobile/tablet/desktop vocabulary.
    const type = deviceInfo.deviceType;
    let deviceType: NativeDeviceInfo["deviceType"] = "mobile";
    if (type === "tablet") {
      deviceType = "tablet";
    } else if (type === "2in1") {
      deviceType = "desktop";
    }
    return {
      label: deviceInfo.marketName ?? deviceInfo.productModel ?? "HarmonyOS Device",
      deviceType,
      os: "HarmonyOS",
      osVersion: deviceInfo.osFullName ?? String(deviceInfo.majorVersion ?? ""),
      surface: deviceType === "desktop" ? "desktop" : "mobile",
      appVersion: "",
    };
  }
}

// ---- minimal base64 helpers for binary request/response bodies ----

const B64 = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/";

function arrayBufferToBase64(buffer: ArrayBuffer): string {
  const bytes = new Uint8Array(buffer);
  let out = "";
  let index = 0;
  for (; index + 2 < bytes.length; index += 3) {
    const triple = (bytes[index] << 16) | (bytes[index + 1] << 8) | bytes[index + 2];
    out += B64[(triple >> 18) & 63] + B64[(triple >> 12) & 63] + B64[(triple >> 6) & 63] + B64[triple & 63];
  }
  const remainder = bytes.length - index;
  if (remainder === 1) {
    const value = bytes[index] << 16;
    out += B64[(value >> 18) & 63] + B64[(value >> 12) & 63] + "==";
  } else if (remainder === 2) {
    const value = (bytes[index] << 16) | (bytes[index + 1] << 8);
    out += B64[(value >> 18) & 63] + B64[(value >> 12) & 63] + B64[(value >> 6) & 63] + "=";
  }
  return out;
}

function base64ToArrayBuffer(input: string): ArrayBuffer {
  const clean = input.replace(/=+$/, "");
  const bytes: number[] = [];
  let buffer = 0;
  let bits = 0;
  for (const char of clean) {
    const position = B64.indexOf(char);
    if (position < 0) {
      continue;
    }
    buffer = (buffer << 6) | position;
    bits += 6;
    if (bits >= 8) {
      bits -= 8;
      bytes.push((buffer >> bits) & 0xff);
    }
  }
  return new Uint8Array(bytes).buffer;
}

function dirname(path: string): string {
  const index = path.lastIndexOf("/");
  return index > 0 ? path.slice(0, index) : path;
}
