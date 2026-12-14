/**
 * ArkJS runtime shims. The HarmonyOS ArkTS VM (and the Node smoke test) do not expose every Web
 * global the `effect` HTTP stack and `@t3tools/shared` crypto path assume. This module installs the
 * missing pieces exactly once, before the kernel runtime is constructed, mirroring what
 * `apps/mobile-nitro/src/platform/globals.ts` does for the Nitro UI VM.
 *
 * Order matters: `installGlobals()` must run before any module that reads these at import time.
 * The bundle entry calls it first thing.
 */

import { getNativeHost } from "./nativeHost.ts";

let installed = false;

interface ConstructorShim {
  new (...args: unknown[]): unknown;
}

/**
 * Install the global shims the kernel depends on. Idempotent: safe to call multiple times, only the
 * first call mutates `globalThis`.
 */
export function installGlobals(): void {
  if (installed) return;
  installed = true;

  installTextEncoding();
  installUrl();
  installCrypto();
  installTimers();
  installFetchPrimitives();
}

// ---- TextEncoder / TextDecoder -------------------------------------------------------------

function installTextEncoding(): void {
  const global = globalThis as Record<string, unknown>;
  if (typeof global["TextEncoder"] === "function" && typeof global["TextDecoder"] === "function") {
    return;
  }
  // Pure-JS UTF-8 codecs: deterministic and host-independent, so they work at import time and on device.
  global["TextEncoder"] = PolyfillTextEncoder;
  global["TextDecoder"] = PolyfillTextDecoder;
}

// Minimal UTF-8 encoders used when the native Kit bridge is unavailable. They cover the BMP and
// supplementary planes, which is all the JSON/DPoP paths exercise.
const PolyfillTextEncoder = class {
  encode(input = ""): Uint8Array {
    const bytes: number[] = [];
    for (const codePoint of iterateCodePoints(input)) {
      if (codePoint < 0x80) {
        bytes.push(codePoint);
      } else if (codePoint < 0x800) {
        bytes.push(0xc0 | (codePoint >> 6), 0x80 | (codePoint & 0x3f));
      } else if (codePoint < 0x10000) {
        bytes.push(
          0xe0 | (codePoint >> 12),
          0x80 | ((codePoint >> 6) & 0x3f),
          0x80 | (codePoint & 0x3f),
        );
      } else {
        bytes.push(
          0xf0 | (codePoint >> 18),
          0x80 | ((codePoint >> 12) & 0x3f),
          0x80 | ((codePoint >> 6) & 0x3f),
          0x80 | (codePoint & 0x3f),
        );
      }
    }
    return Uint8Array.from(bytes);
  }
};

const PolyfillTextDecoder = class {
  decode(input?: ArrayBuffer | ArrayBufferView): string {
    const bytes = toUint8Array(input);
    let result = "";
    let index = 0;
    while (index < bytes.length) {
      const byte = bytes[index] as number;
      let codePoint: number;
      if (byte < 0x80) {
        codePoint = byte;
        index += 1;
      } else if ((byte & 0xe0) === 0xc0) {
        codePoint = ((byte & 0x1f) << 6) | (bytes[index + 1] as number & 0x3f);
        index += 2;
      } else if ((byte & 0xf0) === 0xe0) {
        codePoint =
          ((byte & 0x0f) << 12) | ((bytes[index + 1] as number & 0x3f) << 6) | (bytes[index + 2] as number & 0x3f);
        index += 3;
      } else {
        codePoint =
          ((byte & 0x07) << 18) |
          ((bytes[index + 1] as number & 0x3f) << 12) |
          ((bytes[index + 2] as number & 0x3f) << 6) |
          (bytes[index + 3] as number & 0x3f);
        index += 4;
      }
      result += String.fromCodePoint(codePoint);
    }
    return result;
  }
};

function* iterateCodePoints(input: string): Generator<number> {
  for (let index = 0; index < input.length; index += 1) {
    const codeUnit = input.charCodeAt(index);
    if (codeUnit >= 0xd800 && codeUnit <= 0xdbff && index + 1 < input.length) {
      const low = input.charCodeAt(index + 1);
      if (low >= 0xdc00 && low <= 0xdfff) {
        yield ((codeUnit - 0xd800) << 10) + (low - 0xdc00) + 0x10000;
        index += 1;
        continue;
      }
    }
    yield codeUnit;
  }
}

function toUint8Array(input?: ArrayBuffer | ArrayBufferView): Uint8Array {
  if (input === undefined) return new Uint8Array(0);
  if (input instanceof ArrayBuffer) return new Uint8Array(input);
  return new Uint8Array(input.buffer, input.byteOffset, input.byteLength);
}

// ---- URL / URLSearchParams / URL.parse ------------------------------------------------------

function installUrl(): void {
  const global = globalThis as Record<string, unknown>;
  if (typeof global["URL"] !== "function") {
    const host = tryHost();
    const UrlCtor = host?.url?.URL as (new (input: string, base?: string) => UrlLike) | undefined;
    if (UrlCtor !== undefined) {
      global["URL"] = UrlCtor;
    }
  }
  if (typeof global["URLSearchParams"] !== "function") {
    const host = tryHost();
    const ParamsCtor = host?.url?.URLSearchParams as ConstructorShim | undefined;
    if (ParamsCtor !== undefined) {
      global["URLSearchParams"] = ParamsCtor;
    }
  }
  // ES2024 `URL.parse` / `URL.canParse` return null/false on failure instead of throwing.
  const UrlCtor = global["URL"] as (UrlCtorStatic & { parse?: unknown; canParse?: unknown }) | undefined;
  if (typeof UrlCtor === "function" && typeof UrlCtor.parse !== "function") {
    UrlCtor.parse = (input: string, base?: string): UrlLike | null => {
      try {
        return base === undefined ? new UrlCtor(input) : new UrlCtor(input, base);
      } catch {
        return null;
      }
    };
  }
  if (typeof UrlCtor === "function" && typeof UrlCtor.canParse !== "function") {
    UrlCtor.canParse = (input: string, base?: string): boolean => {
      try {
        if (base === undefined) {
          new UrlCtor(input);
        } else {
          new UrlCtor(input, base);
        }
        return true;
      } catch {
        return false;
      }
    };
  }
}

interface UrlLike {
  readonly href: string;
  readonly origin: string;
  readonly pathname: string;
  readonly search: string;
  readonly hash: string;
  toString(): string;
}

interface UrlCtorStatic {
  new (input: string, base?: string): UrlLike;
  parse?: (input: string, base?: string) => UrlLike | null;
  prototype: unknown;
}

// ---- crypto.getRandomValues / randomUUID ----------------------------------------------------

function installCrypto(): void {
  const global = globalThis as Record<string, unknown>;
  const existing = global["crypto"] as CryptoShim | undefined;
  if (existing !== undefined && typeof existing.getRandomValues === "function") {
    return;
  }
  const host = tryHost();
  const cryptoShim: CryptoShim = {
    getRandomValues<T extends ArrayBufferView | null>(array: T): T {
      if (array === null) return array;
      const bytes = host === null ? fallbackRandom(array.byteLength) : host.randomBytes(array.byteLength);
      new Uint8Array(array.buffer, array.byteOffset, array.byteLength).set(bytes);
      return array;
    },
    randomUUID(): string {
      return randomUuidFrom(host);
    },
  };
  global["crypto"] = cryptoShim;
}

interface CryptoShim {
  getRandomValues<T extends ArrayBufferView | null>(array: T): T;
  randomUUID(): string;
}

function fallbackRandom(length: number): Uint8Array {
  const bytes = new Uint8Array(length);
  for (let index = 0; index < length; index += 1) {
    bytes[index] = Math.floor(Math.random() * 256);
  }
  return bytes;
}

function randomUuidFrom(host: ReturnType<typeof tryHost>): string {
  const bytes = host === null ? fallbackRandom(16) : host.randomBytes(16);
  bytes[6] = ((bytes[6] as number) & 0x0f) | 0x40; // version 4
  bytes[8] = ((bytes[8] as number) & 0x3f) | 0x80; // variant 10xx
  const hex: string[] = [];
  for (const byte of bytes) hex.push((byte as number).toString(16).padStart(2, "0"));
  const raw = hex.join("");
  return `${raw.slice(0, 8)}-${raw.slice(8, 12)}-${raw.slice(12, 16)}-${raw.slice(16, 20)}-${raw.slice(20)}`;
}

// ---- clearTimeout / clearInterval tolerating undefined --------------------------------------

function installTimers(): void {
  const global = globalThis as Record<string, unknown>;
  const nativeClearTimeout = global["clearTimeout"] as ((handle?: unknown) => void) | undefined;
  const nativeClearInterval = global["clearInterval"] as ((handle?: unknown) => void) | undefined;
  if (typeof nativeClearTimeout === "function") {
    global["clearTimeout"] = (handle?: unknown) => {
      if (handle !== undefined && handle !== null) nativeClearTimeout(handle);
    };
  }
  if (typeof nativeClearInterval === "function") {
    global["clearInterval"] = (handle?: unknown) => {
      if (handle !== undefined && handle !== null) nativeClearInterval(handle);
    };
  }
}

// ---- Headers / Request / Response / FormData -------------------------------------------------

function installFetchPrimitives(): void {
  const global = globalThis as Record<string, unknown>;
  if (typeof global["Headers"] !== "function") global["Headers"] = PolyfillHeaders;
  if (typeof global["FormData"] !== "function") global["FormData"] = PolyfillFormData;
  // Request/Response are only needed when the kernel constructs them; the ohos HTTP adapter builds
  // Response-shaped objects directly, but effect's HttpApiClient feature-detects these globals.
  if (typeof global["Request"] !== "function") global["Request"] = PolyfillRequest;
  if (typeof global["Response"] !== "function") global["Response"] = PolyfillResponse;
}

type HeaderStore = Map<string, string>;

function normalizeHeaderName(name: string): string {
  return name.trim().toLowerCase();
}

class PolyfillHeaders {
  #store: HeaderStore = new Map();

  constructor(init?: Record<string, string> | readonly (readonly [string, string])[]) {
    if (init !== undefined) {
      if (Array.isArray(init)) {
        for (const [name, value] of init as readonly (readonly [string, string])[]) {
          this.#store.set(normalizeHeaderName(name), String(value));
        }
      } else {
        for (const [name, value] of Object.entries(init as Record<string, string>)) {
          this.#store.set(normalizeHeaderName(name), String(value));
        }
      }
    }
  }

  get(name: string): string | null {
    return this.#store.get(normalizeHeaderName(name)) ?? null;
  }

  set(name: string, value: string): void {
    this.#store.set(normalizeHeaderName(name), String(value));
  }

  has(name: string): boolean {
    return this.#store.has(normalizeHeaderName(name));
  }

  delete(name: string): void {
    this.#store.delete(normalizeHeaderName(name));
  }

  forEach(callback: (value: string, name: string) => void): void {
    for (const [name, value] of this.#store) callback(value, name);
  }

  entries(): IterableIterator<[string, string]> {
    return this.#store.entries();
  }

  keys(): IterableIterator<string> {
    return this.#store.keys();
  }

  values(): IterableIterator<string> {
    return this.#store.values();
  }

  [Symbol.iterator](): IterableIterator<[string, string]> {
    return this.#store.entries();
  }
}

class PolyfillFormData {
  #entries: [string, unknown][] = [];

  append(name: string, value: unknown): void {
    this.#entries.push([name, value]);
  }

  set(name: string, value: unknown): void {
    const index = this.#entries.findIndex(([key]) => key === name);
    if (index === -1) this.#entries.push([name, value]);
    else this.#entries[index] = [name, value];
  }

  delete(name: string): void {
    this.#entries = this.#entries.filter(([key]) => key !== name);
  }

  get(name: string): unknown {
    return this.#entries.find(([key]) => key === name)?.[1] ?? null;
  }

  has(name: string): boolean {
    return this.#entries.some(([key]) => key === name);
  }

  forEach(callback: (value: unknown, name: string) => void): void {
    for (const [name, value] of this.#entries) callback(value, name);
  }
}

class PolyfillRequest {
  readonly method: string;
  readonly url: string;
  readonly headers: PolyfillHeaders;
  readonly body: unknown;

  constructor(input: string | { url: string; method?: string; headers?: unknown; body?: unknown }, init?: { method?: string; headers?: unknown; body?: unknown }) {
    const source = typeof input === "string" ? { url: input } : input;
    this.url = source.url;
    this.method = (init?.method ?? source.method ?? "GET").toUpperCase();
    this.headers = toHeaders(init?.headers ?? source.headers);
    this.body = init?.body ?? source.body;
  }
}

class PolyfillResponse {
  readonly status: number;
  readonly ok: boolean;
  readonly headers: PolyfillHeaders;
  readonly url: string;
  #body: string;

  constructor(body?: string, init?: { status?: number; headers?: unknown; statusText?: string }) {
    this.#body = body ?? "";
    this.status = init?.status ?? 200;
    this.ok = this.status >= 200 && this.status < 300;
    this.headers = toHeaders(init?.headers);
    this.url = "";
  }

  async text(): Promise<string> {
    return this.#body;
  }

  async json(): Promise<unknown> {
    return JSON.parse(this.#body);
  }

  async arrayBuffer(): Promise<ArrayBuffer> {
    const encoded = new TextEncoder().encode(this.#body);
    return encoded.buffer.slice(encoded.byteOffset, encoded.byteOffset + encoded.byteLength);
  }
}

function toHeaders(init: unknown): PolyfillHeaders {
  if (init instanceof PolyfillHeaders) return init;
  if (init === undefined || init === null) return new PolyfillHeaders();
  if (Array.isArray(init)) return new PolyfillHeaders(init as readonly (readonly [string, string])[]);
  return new PolyfillHeaders(init as Record<string, string>);
}

// ---- host access helpers ---------------------------------------------------------------------

import type { NativeHost } from "./nativeHost.ts";

function tryHost(): NativeHost | null {
  try {
    return getNativeHost();
  } catch {
    return null;
  }
}
