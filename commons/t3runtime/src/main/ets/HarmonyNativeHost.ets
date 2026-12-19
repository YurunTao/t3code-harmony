/**
 * HarmonyOS native host — the on-device implementation of the `NativeHost` contract the bundled runtime
 * consumes. Every method maps a runtime need onto a HarmonyOS SDK API 26 kit.
 */

import { common, Want } from "@kit.AbilityKit";
import { hilog } from "@kit.PerformanceAnalysisKit";
import { http, webSocket, connection } from "@kit.NetworkKit";
import { asset } from "@kit.AssetStoreKit";
import { fileIo as fs } from "@kit.CoreFileKit";
import { cryptoFramework } from "@kit.CryptoArchitectureKit";
import { util } from "@kit.ArkTS";
import { BusinessError, deviceInfo, pasteboard, systemDateTime } from "@kit.BasicServicesKit";
import {
  type NativeHost,
  type NativeSocketBridge,
  type NativeSubscription,
  type NativeHttpRequest,
  type NativeHttpResponse,
  type NativeNetworkPath,
  type NativeNetworkKind,
  type NativeDeviceInfo,
  type NativeHeader,
  type NativeUrlProviders,
} from "../js/t3runtime.js";
import { OHOS_URL_PROVIDERS } from "../js/ohosUrlShim.js";
import { AppStateManager } from "./AppStateManager.ets";

const LOG_DOMAIN = 0x5433; // "T3"
const LOG_TAG = "T3Runtime";
// HarmonyOS AssetStore enforces a 1024-byte ceiling on SECRET; larger values (such as multi-environment
// catalogs) fall back to atomic el2 files under filesDir/t3-secure.
const ASSET_STORE_MAX_BYTES = 1024;

type NativeDeviceType = "mobile" | "tablet" | "desktop";

const utf8Encoder = util.TextEncoder.create("utf-8");
const utf8Decoder = util.TextDecoder.create("utf-8");
const base64Helper = new util.Base64Helper();

function encodeUtf8(value: string): Uint8Array {
  return utf8Encoder.encodeInto(value);
}

function decodeUtf8(bytes: Uint8Array): string {
  return utf8Decoder.decodeToString(bytes);
}

function arrayBufferToBase64(buffer: ArrayBuffer): string {
  return base64Helper.encodeToStringSync(new Uint8Array(buffer));
}

function base64ToArrayBuffer(input: string): ArrayBuffer {
  const bytes = base64Helper.decodeSync(input);
  return bytes.buffer.slice(bytes.byteOffset, bytes.byteOffset + bytes.byteLength);
}

function sanitizeKeyFilename(key: string): string {
  return key.replace(/[^A-Za-z0-9._-]/g, "_") + ".dat";
}

function dirname(path: string): string {
  const index = path.lastIndexOf("/");
  return index > 0 ? path.slice(0, index) : path;
}

/** Maps a WebSocket onto the listener-based bridge the runtime's ported `Connection` drives. */
class WebSocketBridge implements NativeSocketBridge {
  private readonly socket: webSocket.WebSocket;
  private readonly url: string;
  private readonly options: webSocket.WebSocketRequestOptions;
  private readonly logError: (message: string) => void;
  private closed: boolean = false;
  private connectStarted: boolean = false;
  private errorListeners: ((message: string) => void)[] = [];
  private closeListeners: ((code: number, reason: string) => void)[] = [];

  constructor(
    socket: webSocket.WebSocket,
    url: string,
    options: webSocket.WebSocketRequestOptions,
    logError: (message: string) => void,
  ) {
    this.socket = socket;
    this.url = url;
    this.options = options;
    this.logError = logError;
    // Defer connect() to the microtask turn so OhosWebSocketConnection & Effect attach all
    // open/message/error/close listeners BEFORE HarmonyOS initiates the handshake.
    Promise.resolve().then(() => {
      this.startConnect();
    });
  }

  private startConnect(): void {
    if (this.closed || this.connectStarted) {
      return;
    }
    this.connectStarted = true;
    this.socket.connect(this.url, this.options).catch((error: BusinessError) => {
      const message = error?.message ?? String(error);
      this.logError(`WebSocket connect failed: ${message}`);
      if (!this.closed) {
        this.closed = true;
        const errs = this.errorListeners.slice();
        for (let i = 0; i < errs.length; i++) {
          errs[i](message);
        }
        const closes = this.closeListeners.slice();
        for (let i = 0; i < closes.length; i++) {
          closes[i](1006, message);
        }
      }
    });
  }

  async send(data: string | ArrayBuffer): Promise<void> {
    if (this.closed) {
      return;
    }
    await this.socket.send(data);
  }

  close(code?: number, reason?: string): void {
    if (this.closed) {
      return;
    }
    this.closed = true;
    const options: webSocket.WebSocketCloseOptions = {
      code: code ?? 1000,
      reason: reason ?? "",
    };
    this.socket.close(options).catch(() => {
      // already tearing down
    });
  }

  addOnOpenedListener(listener: () => void): NativeSubscription {
    const wrapped = (err: BusinessError, _value: Object): void => {
      if (!err) {
        listener();
      }
    };
    this.socket.on("open", wrapped);
    return {
      remove: (): void => {
        try {
          this.socket.off("open", wrapped);
        } catch {
          // socket already gone
        }
      },
    };
  }

  addOnMessageReceivedListener(listener: (data: string | ArrayBuffer) => void): NativeSubscription {
    const wrapped = (err: BusinessError, value: string | ArrayBuffer): void => {
      if (!err) {
        listener(value);
      }
    };
    this.socket.on("message", wrapped);
    return {
      remove: (): void => {
        try {
          this.socket.off("message", wrapped);
        } catch {
          // socket already gone
        }
      },
    };
  }

  addOnClosedListener(listener: (code: number, reason: string) => void): NativeSubscription {
    this.closeListeners.push(listener);
    const wrapped = (err: BusinessError, value: webSocket.CloseResult): void => {
      this.closed = true;
      if (!err && value !== undefined && value !== null) {
        listener(value.code, value.reason);
      } else {
        listener(1006, "");
      }
    };
    this.socket.on("close", wrapped);
    return {
      remove: (): void => {
        const idx = this.closeListeners.indexOf(listener);
        if (idx >= 0) {
          this.closeListeners.splice(idx, 1);
        }
        try {
          this.socket.off("close", wrapped);
        } catch {
          // socket already gone
        }
      },
    };
  }

  addOnErrorListener(listener: (message: string) => void): NativeSubscription {
    this.errorListeners.push(listener);
    const wrapped = (err: BusinessError): void => {
      listener(err?.message ?? String(err));
    };
    this.socket.on("error", wrapped);
    return {
      remove: (): void => {
        const idx = this.errorListeners.indexOf(listener);
        if (idx >= 0) {
          this.errorListeners.splice(idx, 1);
        }
        try {
          this.socket.off("error", wrapped);
        } catch {
          // socket already gone
        }
      },
    };
  }
}

export class HarmonyNativeHost implements NativeHost {
  private readonly cacheRoot: string;
  private readonly secureRoot: string;
  private abilityContext: common.UIAbilityContext | undefined = undefined;
  private netConnection: connection.NetConnection | undefined = undefined;
  private lastNetPath: NativeNetworkPath = { status: "unknown", kind: "other" };
  private netListeners: ((path: NativeNetworkPath) => void)[] = [];
  private appListeners: ((state: "active" | "background") => void)[] = [];
  private cachedRandom: cryptoFramework.Random | undefined = undefined;
  private writeChains: Map<string, Promise<void>> = new Map();

  readonly url: NativeUrlProviders = OHOS_URL_PROVIDERS;

  constructor(cacheRoot: string, filesRoot?: string, abilityContext?: common.UIAbilityContext) {
    this.cacheRoot = cacheRoot;
    const baseFiles = filesRoot !== undefined && filesRoot.length > 0 ? filesRoot : cacheRoot;
    this.secureRoot = `${baseFiles}/t3-secure`;
    this.abilityContext = abilityContext;
  }

  setAbilityContext(ctx: common.UIAbilityContext): void {
    this.abilityContext = ctx;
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

  // ---- HTTP ----

  private isRetryableSocketError(code: number | undefined): boolean {
    // 2300052 = CURLE_GOT_NOTHING, 2300055 = CURLE_SEND_ERROR (stale pooled EPIPE),
    // 2300056 = CURLE_RECV_ERROR (peer closed keep-alive socket).
    return code === 2300052 || code === 2300055 || code === 2300056;
  }

  private async executeHttpOnce(
    request: NativeHttpRequest,
    forceFreshConnection: boolean,
  ): Promise<NativeHttpResponse> {
    const httpRequest = http.createHttp();
    try {
      const method = this.toHttpMethod(request.method);
      const header: Record<string, string> = {};
      for (let i = 0; i < request.headers.length; i++) {
        const pair = request.headers[i];
        header[pair[0]] = pair[1];
      }
      if (forceFreshConnection) {
        header["Connection"] = "close";
      }
      const options: http.HttpRequestOptions = {
        method,
        header,
        usingCache: false,
        connectTimeout: 15000,
        readTimeout: 30000,
      };
      if (request.bodyBase64 !== undefined && request.bodyBase64.length > 0) {
        const buf = base64ToArrayBuffer(request.bodyBase64);
        if (buf.byteLength > 0) {
          options.extraData = buf;
        }
      } else if (request.body !== undefined && request.body.length > 0) {
        options.extraData = request.body;
      }
      const response = await httpRequest.request(request.url, options);
      const headers: NativeHeader[] = [];
      if (response.header !== undefined && response.header !== null && typeof response.header === "object") {
        const rawHeaders = response.header as Record<string, Object>;
        const keys = Object.keys(rawHeaders);
        for (let i = 0; i < keys.length; i++) {
          const key = keys[i];
          const value = rawHeaders[key];
          if (Array.isArray(value)) {
            for (let j = 0; j < value.length; j++) {
              headers.push([key, String(value[j])]);
            }
          } else if (value !== undefined && value !== null) {
            headers.push([key, String(value)]);
          }
        }
      }
      const body = response.result;
      if (typeof body === "string") {
        if (response.responseCode >= 400) {
          this.log("warn", `HTTP ${request.method} ${request.url} -> ${response.responseCode}: ${body.slice(0, 300)}`);
        }
        return {
          status: response.responseCode,
          headers,
          bodyText: body,
        };
      }
      if (body instanceof ArrayBuffer) {
        return {
          status: response.responseCode,
          headers,
          bodyText: "",
          bodyBase64: arrayBufferToBase64(body),
        };
      }
      return {
        status: response.responseCode,
        headers,
        bodyText: body !== undefined && body !== null ? JSON.stringify(body) : "",
      };
    } finally {
      httpRequest.destroy();
    }
  }

  async request(request: NativeHttpRequest): Promise<NativeHttpResponse> {
    try {
      return await this.executeHttpOnce(request, false);
    } catch (firstError) {
      const firstBiz = firstError as BusinessError;
      if (this.isRetryableSocketError(firstBiz?.code)) {
        this.log(
          "warn",
          `HTTP ${request.method} ${request.url} hit stale socket (${firstBiz?.code}), retrying on fresh connection`,
        );
        try {
          return await this.executeHttpOnce(request, true);
        } catch (retryError) {
          const retryBiz = retryError as BusinessError;
          this.log(
            "error",
            `HTTP ${request.method} ${request.url} failed (${retryBiz?.code ?? "?"}): ${retryBiz?.message ?? String(retryError)}`,
          );
          throw new Error(
            `HTTP ${request.method} ${request.url} failed (${retryBiz?.code ?? "?"}): ${retryBiz?.message ?? String(retryError)}`,
          );
        }
      }
      this.log(
        "error",
        `HTTP ${request.method} ${request.url} failed (${firstBiz?.code ?? "?"}): ${firstBiz?.message ?? String(firstError)}`,
      );
      throw new Error(
        `HTTP ${request.method} ${request.url} failed (${firstBiz?.code ?? "?"}): ${firstBiz?.message ?? String(firstError)}`,
      );
    }
  }

  async uploadLocalFile(
    url: string,
    localPath: string,
    mimeType: string,
    sizeBytes: number,
  ): Promise<number> {
    let file: fs.File | undefined = undefined;
    let buf: ArrayBuffer;
    try {
      file = fs.openSync(localPath, fs.OpenMode.READ_ONLY);
      const stat = fs.statSync(file.fd);
      const byteLen = stat.size > 0 ? stat.size : sizeBytes;
      if (byteLen <= 0) {
        throw new Error("Local attachment file is empty.");
      }
      buf = new ArrayBuffer(byteLen);
      let offset = 0;
      while (offset < byteLen) {
        const read = fs.readSync(file.fd, buf, { offset, length: byteLen - offset });
        if (read <= 0) {
          break;
        }
        offset += read;
      }
      if (offset !== byteLen) {
        buf = buf.slice(0, offset);
      }
    } finally {
      if (file !== undefined) {
        try {
          fs.closeSync(file);
        } catch {
          // ignore close errors
        }
      }
    }

    const doUpload = async (fresh: boolean): Promise<number> => {
      const httpRequest = http.createHttp();
      try {
        const header: Record<string, string> = {};
        header["Content-Type"] = mimeType;
        header["Content-Length"] = String(buf.byteLength);
        if (fresh) {
          header["Connection"] = "close";
        }
        const options: http.HttpRequestOptions = {
          method: http.RequestMethod.POST,
          header,
          extraData: buf,
          usingCache: false,
          connectTimeout: 20000,
          readTimeout: 120000,
        };
        const response = await httpRequest.request(url, options);
        if (response.responseCode >= 400) {
          const detail = typeof response.result === "string" ? response.result.slice(0, 240) : "";
          this.log("warn", `Upload POST ${url} -> ${response.responseCode}: ${detail}`);
        }
        return response.responseCode;
      } finally {
        httpRequest.destroy();
      }
    };

    try {
      return await doUpload(false);
    } catch (firstError) {
      const firstBiz = firstError as BusinessError;
      if (this.isRetryableSocketError(firstBiz?.code)) {
        this.log("warn", `Upload POST hit stale socket (${firstBiz?.code}), retrying`);
        return await doUpload(true);
      }
      throw new Error(
        `Upload failed (${firstBiz?.code ?? "?"}): ${firstBiz?.message ?? String(firstError)}`,
      );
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
      case "HEAD":
        return http.RequestMethod.HEAD;
      case "OPTIONS":
        return http.RequestMethod.OPTIONS;
      case "PATCH":
        return "PATCH" as http.RequestMethod;
      default:
        return http.RequestMethod.GET;
    }
  }

  // ---- WebSocket (handshake headers ride natively -> directWebSocketHeaders: true) ----

  openWebSocket(url: string, headers: readonly NativeHeader[]): NativeSocketBridge {
    const socket = webSocket.createWebSocket();
    const header: Record<string, string> = {};
    for (let i = 0; i < headers.length; i++) {
      const pair = headers[i];
      header[pair[0]] = pair[1];
    }
    const options: webSocket.WebSocketRequestOptions = { header };
    return new WebSocketBridge(socket, url, options, (message: string) => {
      this.log("error", message);
    });
  }

  // ---- Network status (event-driven via connection.createNetConnection — zero polling!) ----

  currentNetworkPath(): NativeNetworkPath {
    return this.readNetPath();
  }

  onNetworkPathChange(listener: (path: NativeNetworkPath) => void): NativeSubscription {
    this.netListeners.push(listener);
    this.ensureNetObserver();
    return {
      remove: (): void => {
        const index = this.netListeners.indexOf(listener);
        if (index >= 0) {
          this.netListeners.splice(index, 1);
        }
        if (this.netListeners.length === 0) {
          this.stopNetObserver();
        }
      },
    };
  }

  private notifyNetPathIfChanged(): void {
    const next = this.readNetPath();
    if (next.status !== this.lastNetPath.status || next.kind !== this.lastNetPath.kind) {
      this.lastNetPath = next;
      const snapshot = this.netListeners.slice();
      for (let i = 0; i < snapshot.length; i++) {
        snapshot[i](next);
      }
    }
  }

  private ensureNetObserver(): void {
    if (this.netConnection !== undefined) {
      return;
    }
    this.lastNetPath = this.readNetPath();
    try {
      const conn = connection.createNetConnection();
      this.netConnection = conn;
      conn.on("netAvailable", (_handle: connection.NetHandle) => {
        this.notifyNetPathIfChanged();
      });
      conn.on("netCapabilitiesChange", (_info: connection.NetCapabilityInfo) => {
        this.notifyNetPathIfChanged();
      });
      conn.on("netLost", (_handle: connection.NetHandle) => {
        this.notifyNetPathIfChanged();
      });
      conn.on("netUnavailable", () => {
        this.notifyNetPathIfChanged();
      });
      conn.register((err: BusinessError) => {
        if (err) {
          this.log("warn", `NetConnection register failed: ${err.message ?? String(err)}`);
        }
      });
    } catch (err) {
      this.log("warn", `Failed to initialize NetConnection observer: ${String(err)}`);
      this.netConnection = undefined;
    }
  }

  private stopNetObserver(): void {
    if (this.netConnection !== undefined) {
      const conn = this.netConnection;
      this.netConnection = undefined;
      try {
        conn.unregister((_err: BusinessError) => {
          // unregistered cleanly
        });
      } catch {
        // ignore teardown errors
      }
    }
  }

  private readNetPath(): NativeNetworkPath {
    try {
      const netHandle = connection.getDefaultNetSync();
      if (netHandle === undefined || netHandle === null || netHandle.netId === 0) {
        return { status: "offline", kind: "other" };
      }
      const caps = connection.getNetCapabilitiesSync(netHandle);
      if (caps === undefined || caps === null) {
        return { status: "offline", kind: "other" };
      }
      let hasInternet = false;
      const netCaps = caps.networkCap ?? [];
      for (let i = 0; i < netCaps.length; i++) {
        if (
          netCaps[i] === connection.NetCap.NET_CAPABILITY_INTERNET ||
          netCaps[i] === connection.NetCap.NET_CAPABILITY_VALIDATED
        ) {
          hasInternet = true;
          break;
        }
      }
      let kind: NativeNetworkKind = "other";
      const bearers = caps.bearerTypes ?? [];
      for (let i = 0; i < bearers.length; i++) {
        if (bearers[i] === connection.NetBearType.BEARER_WIFI) {
          kind = "wifi";
          break;
        }
        if (bearers[i] === connection.NetBearType.BEARER_ETHERNET) {
          kind = "ethernet";
          break;
        }
        if (bearers[i] === connection.NetBearType.BEARER_CELLULAR) {
          kind = "cellular";
        }
      }
      return { status: hasInternet ? "online" : "offline", kind };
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
      return systemDateTime.getUptime(systemDateTime.TimeType.STARTUP, false);
    } catch {
      return Date.now();
    }
  }

  // ---- Secure storage (AssetStore for <= 1024B secrets, el2 filesDir fallback for large catalogs) ----

  async getSecureItem(key: string): Promise<string | undefined> {
    try {
      const query: asset.AssetMap = new Map();
      query.set(asset.Tag.ALIAS, encodeUtf8(key));
      query.set(asset.Tag.RETURN_TYPE, asset.ReturnType.ALL);
      const list = await asset.query(query);
      if (list.length > 0) {
        const secret = list[0].get(asset.Tag.SECRET);
        if (secret instanceof Uint8Array) {
          return decodeUtf8(secret);
        }
      }
    } catch {
      // Fall through to el2 file storage when asset does not exist or exceeds AssetStore limits.
    }
    return await this.readTextFile(this.secureFilePath(key));
  }

  async setSecureItem(key: string, value: string): Promise<void> {
    const bytes = encodeUtf8(value);
    if (bytes.byteLength <= ASSET_STORE_MAX_BYTES) {
      try {
        const attr: asset.AssetMap = new Map();
        attr.set(asset.Tag.ALIAS, encodeUtf8(key));
        attr.set(asset.Tag.SECRET, bytes);
        attr.set(asset.Tag.ACCESSIBILITY, asset.Accessibility.DEVICE_FIRST_UNLOCKED);
        attr.set(asset.Tag.CONFLICT_RESOLUTION, asset.ConflictResolution.OVERWRITE);
        await asset.add(attr);
        await this.unlinkIfExists(this.secureFilePath(key));
        return;
      } catch {
        // Fall back to el2 sandbox file if AssetStore rejects the item on an emulator/device.
      }
    }
    await this.removeAssetEntry(key);
    await this.writeTextFileAtomic(this.secureFilePath(key), value);
  }

  async removeSecureItem(key: string): Promise<void> {
    await this.removeAssetEntry(key);
    await this.unlinkIfExists(this.secureFilePath(key));
  }

  private async removeAssetEntry(key: string): Promise<void> {
    try {
      const query: asset.AssetMap = new Map();
      query.set(asset.Tag.ALIAS, encodeUtf8(key));
      await asset.remove(query);
    } catch {
      // missing is fine
    }
  }

  private secureFilePath(key: string): string {
    return `${this.secureRoot}/${sanitizeKeyFilename(key)}`;
  }

  // ---- File cache (el2 sandbox; non-blocking async I/O + per-path atomic write queue) ----

  async readCacheFile(relativePath: string): Promise<string | undefined> {
    return await this.readTextFile(this.resolve(relativePath));
  }

  async writeCacheFile(relativePath: string, contents: string): Promise<void> {
    await this.writeTextFileAtomic(this.resolve(relativePath), contents);
  }

  async removeCacheFiles(relativePath: string): Promise<void> {
    const absolute = this.resolve(relativePath);
    try {
      const stat = await fs.stat(absolute);
      if (stat.isDirectory()) {
        await fs.rmdir(absolute);
      } else {
        await fs.unlink(absolute);
      }
    } catch {
      // missing is fine
    }
  }

  async cacheFilesSize(relativeDirectory: string): Promise<number> {
    const absolute = this.resolve(relativeDirectory);
    try {
      return await this.directorySize(absolute);
    } catch {
      return 0;
    }
  }

  private async readTextFile(absolute: string): Promise<string | undefined> {
    try {
      const exists = await fs.access(absolute);
      if (!exists) {
        return undefined;
      }
      const stat = await fs.stat(absolute);
      if (stat.size <= 0) {
        return "";
      }
      const file = await fs.open(absolute, fs.OpenMode.READ_ONLY);
      try {
        const buffer = new ArrayBuffer(stat.size);
        await fs.read(file.fd, buffer);
        return decodeUtf8(new Uint8Array(buffer));
      } finally {
        await fs.close(file).catch(() => undefined);
      }
    } catch {
      return undefined;
    }
  }

  private writeTextFileAtomic(absolute: string, contents: string): Promise<void> {
    const prev = this.writeChains.get(absolute) ?? Promise.resolve();
    const next = prev
      .catch(() => undefined)
      .then(async (): Promise<void> => {
        await this.ensureDir(dirname(absolute));
        const tmp = `${absolute}.tmp`;
        const file = await fs.open(tmp, fs.OpenMode.READ_WRITE | fs.OpenMode.CREATE | fs.OpenMode.TRUNC);
        try {
          await fs.write(file.fd, contents);
        } finally {
          await fs.close(file).catch(() => undefined);
        }
        await fs.moveFile(tmp, absolute, 0);
      });
    this.writeChains.set(absolute, next);
    next.finally(() => {
      if (this.writeChains.get(absolute) === next) {
        this.writeChains.delete(absolute);
      }
    });
    return next;
  }

  private async unlinkIfExists(absolute: string): Promise<void> {
    try {
      if (await fs.access(absolute)) {
        await fs.unlink(absolute);
      }
    } catch {
      // ignore
    }
  }

  private async directorySize(absolute: string): Promise<number> {
    let total = 0;
    const entries: string[] = await fs.listFile(absolute);
    for (let i = 0; i < entries.length; i++) {
      const child = `${absolute}/${entries[i]}`;
      const stat = await fs.stat(child);
      if (stat.isDirectory()) {
        total += await this.directorySize(child);
      } else {
        total += stat.size;
      }
    }
    return total;
  }

  private resolve(relativePath: string): string {
    const cleaned = relativePath.replace(/^\/+/, "");
    return cleaned.length > 0 ? `${this.cacheRoot}/${cleaned}` : this.cacheRoot;
  }

  private async ensureDir(path: string): Promise<void> {
    try {
      if (!(await fs.access(path))) {
        await fs.mkdir(path, true);
      }
    } catch {
      await fs.mkdir(path, true).catch(() => undefined);
    }
  }

  // ---- Crypto (reused Random instance) ----

  randomBytes(length: number): Uint8Array {
    if (this.cachedRandom === undefined) {
      this.cachedRandom = cryptoFramework.createRandom();
    }
    const blob = this.cachedRandom.generateRandomSync(length);
    return blob.data;
  }

  digest(algorithm: string, data: Uint8Array): Uint8Array {
    // cryptoFramework names have no dash: "SHA-256" -> "SHA256".
    const name = algorithm.toUpperCase().replace("-", "");
    const md = cryptoFramework.createMd(name);
    md.updateSync({ data });
    const blob = md.digestSync();
    return blob.data;
  }

  // ---- Device identity ----

  deviceInfo(): NativeDeviceInfo {
    const type = deviceInfo.deviceType;
    let deviceType: NativeDeviceType = "mobile";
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

  // ---- External browser & clipboard ----

  async openExternalUrl(url: string): Promise<void> {
    const ctx = this.abilityContext;
    if (ctx === undefined) {
      throw new Error("UIAbilityContext is not attached; cannot open browser.");
    }
    this.log("info", `Opening external URL in system browser: ${url.slice(0, 120)}`);
    try {
      await ctx.openLink(url, { appLinkingOnly: false });
      return;
    } catch (openErr) {
      this.log("warn", `openLink failed, falling back to startAbility(viewData): ${String(openErr)}`);
    }
    const want: Want = {
      action: "ohos.want.action.viewData",
      entities: ["entity.system.browsable"],
      uri: url,
    };
    await ctx.startAbility(want);
  }

  async copyToClipboard(text: string): Promise<void> {
    const data = pasteboard.createData(pasteboard.MIMETYPE_TEXT_PLAIN, text);
    const systemBoard = pasteboard.getSystemPasteboard();
    await systemBoard.setData(data);
  }
}
