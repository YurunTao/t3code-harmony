/**
 * WebSocket adapter: a faithful port of `apps/mobile-nitro/src/platform/webSocketConnection.ts`'s
 * `Connection` state machine, driven by the HarmonyOS `NativeSocketBridge` instead of a Nitro module.
 *
 * It preserves the invariants the kernel's RPC session relies on:
 *  - sends are serialized through an outbox with a per-send timeout (a hung native send kills the socket);
 *  - frames that arrive before `open` are buffered and replayed on open;
 *  - `error` is always dispatched before `close`, even when the native layer reports them out of order.
 *
 * Because `NativeHost.openWebSocket` can attach handshake headers, the kernel runs with
 * `directWebSocketHeaders: true` and skips the browser-only WebSocket-ticket round trip.
 */

import * as Layer from "effect/Layer";
import * as Socket from "effect/socket/Socket";
import { getNativeHost, type NativeSocketBridge, type NativeSubscription } from "./nativeHost.ts";

const CONNECTING = 0;
const OPEN = 1;
const CLOSING = 2;
const CLOSED = 3;
const DEFAULT_SEND_TIMEOUT_MS = 15_000;

interface ConnectionOptions {
  readonly sendTimeoutMs?: number;
}

type EventType = "open" | "message" | "error" | "close";

interface ListenerEntry {
  readonly listener: (event: Socket.WebSocketEvent) => void;
  readonly once: boolean;
}

/** WebSocket-like object the kernel's `Socket.WebSocketConstructor` consumers expect. */
export class OhosWebSocketConnection {
  readyState: number = CONNECTING;

  readonly #native: NativeSocketBridge;
  readonly #sendTimeoutMs: number;
  readonly #listeners = new Map<EventType, ListenerEntry[]>();
  readonly #subscriptions: NativeSubscription[] = [];
  readonly #outbox: (string | ArrayBuffer)[] = [];
  readonly #pendingMessages: (string | ArrayBuffer)[] = [];
  #draining = false;
  #localCloseCode: number | undefined;
  #failed = false;
  #deferClose = false;
  #deferredClosePending = false;

  constructor(native: NativeSocketBridge, options?: ConnectionOptions) {
    this.#native = native;
    this.#sendTimeoutMs = options?.sendTimeoutMs ?? DEFAULT_SEND_TIMEOUT_MS;
    this.#subscriptions.push(
      native.addOnOpenedListener(() => this.#handleOpen()),
      native.addOnMessageReceivedListener((data) => this.#handleMessage(data)),
      native.addOnErrorListener((message) => this.#handleError(new Error(message))),
      native.addOnClosedListener((code) => this.#handleClose(code)),
    );
  }

  addEventListener(
    type: EventType,
    listener: (event: Socket.WebSocketEvent) => void,
    options?: { readonly once?: boolean },
  ): void {
    const entries = this.#listeners.get(type) ?? [];
    if (!entries.some((entry) => entry.listener === listener)) {
      entries.push({ listener, once: options?.once === true });
    }
    this.#listeners.set(type, entries);
  }

  removeEventListener(type: EventType, listener: (event: Socket.WebSocketEvent) => void): void {
    const entries = this.#listeners.get(type);
    if (entries === undefined) return;
    this.#listeners.set(
      type,
      entries.filter((entry) => entry.listener !== listener),
    );
  }

  send(data: string | ArrayBuffer): void {
    if (this.readyState === CONNECTING) {
      throw new Error("InvalidStateError: WebSocket is still connecting");
    }
    if (this.readyState !== OPEN) return;
    this.#outbox.push(data);
    if (!this.#draining) void this.#drain();
  }

  close(code = 1000, reason = ""): void {
    if (this.readyState >= CLOSING) return;
    this.readyState = CLOSING;
    this.#localCloseCode = code;
    this.#outbox.length = 0;
    try {
      this.#native.close(code, reason);
    } catch {
      this.#handleClose(code);
    }
  }

  #sendWithTimeout(payload: string | ArrayBuffer): Promise<void> {
    if (this.#sendTimeoutMs <= 0 || !Number.isFinite(this.#sendTimeoutMs)) {
      return this.#native.send(payload);
    }
    return new Promise<void>((resolve, reject) => {
      let settled = false;
      const timer = setTimeout(() => {
        if (settled) return;
        settled = true;
        reject(new Error(`WebSocket send timed out after ${this.#sendTimeoutMs}ms`));
      }, this.#sendTimeoutMs);
      this.#native.send(payload).then(
        () => {
          if (settled) return;
          settled = true;
          clearTimeout(timer);
          resolve();
        },
        (cause: unknown) => {
          if (settled) return;
          settled = true;
          clearTimeout(timer);
          reject(cause instanceof Error ? cause : new Error(String(cause)));
        },
      );
    });
  }

  async #drain(): Promise<void> {
    this.#draining = true;
    try {
      while (this.#outbox.length > 0 && this.readyState === OPEN) {
        const next = this.#outbox.shift() as string | ArrayBuffer;
        try {
          await this.#sendWithTimeout(next);
        } catch (cause) {
          if (this.readyState >= CLOSING) return;
          const error = cause instanceof Error ? cause : new Error(String(cause));
          this.#deferClose = true;
          this.close(1006);
          this.#deferClose = false;
          this.#handleError(error);
          if (this.#deferredClosePending) {
            this.#deferredClosePending = false;
            this.#handleClose(this.#localCloseCode ?? 1006);
          }
          return;
        }
      }
    } finally {
      this.#draining = false;
    }
  }

  #handleOpen(): void {
    if (this.readyState !== CONNECTING) return;
    this.readyState = OPEN;
    this.#dispatch("open", { type: "open" });
    if (this.#pendingMessages.length > 0 && this.readyState === OPEN) {
      const queued = this.#pendingMessages.splice(0);
      for (const data of queued) {
        if (this.readyState !== OPEN) break;
        this.#dispatch("message", { type: "message", data });
      }
    }
  }

  #handleMessage(data: string | ArrayBuffer): void {
    if (this.readyState === CONNECTING) {
      this.#pendingMessages.push(data);
      return;
    }
    if (this.readyState !== OPEN) return;
    this.#dispatch("message", { type: "message", data });
  }

  #handleError(error: Error): void {
    if (this.readyState === CLOSED || this.#failed) return;
    this.#failed = true;
    this.#dispatch("error", { type: "error", message: error.message });
  }

  #handleClose(nativeCode?: number): void {
    if (this.readyState === CLOSED) return;
    if (this.#deferClose) {
      this.#deferredClosePending = true;
      return;
    }
    this.readyState = CLOSED;
    for (const subscription of this.#subscriptions) subscription.remove();
    const code = this.#localCloseCode ?? nativeCode ?? (this.#failed ? 1006 : 1005);
    this.#dispatch("close", { type: "close", code, reason: "", wasClean: !this.#failed });
  }

  #dispatch(type: EventType, event: Socket.WebSocketEvent): void {
    const entries = this.#listeners.get(type);
    if (entries === undefined || entries.length === 0) return;
    if (entries.some((entry) => entry.once)) {
      this.#listeners.set(
        type,
        entries.filter((entry) => !entry.once),
      );
    }
    const count = entries.length;
    for (let index = 0; index < count; index += 1) {
      (entries[index] as ListenerEntry).listener(event);
    }
  }
}

type SocketOptions =
  | readonly string[]
  | { readonly protocols?: readonly string[]; readonly headers?: Readonly<Record<string, string>> }
  | undefined;

function extractHeaders(options: SocketOptions): [string, string][] {
  if (options === undefined || Array.isArray(options)) return [];
  const headers = options.headers;
  if (headers === undefined) return [];
  return Object.entries(headers).map(([name, value]) => [name, String(value)]);
}

/** The `Socket.WebSocketConstructor` layer the connection graph provides. */
export const ohosWebSocketLayer: Layer.Layer<Socket.WebSocketConstructor> = Layer.succeed(
  Socket.WebSocketConstructor,
  ((url: string, options?: SocketOptions) => {
    const headers = extractHeaders(options);
    const bridge = getNativeHost().openWebSocket(url, headers);
    return new OhosWebSocketConnection(bridge) as unknown as Socket.WebSocket;
  }) as Socket.WebSocketConstructor,
);
