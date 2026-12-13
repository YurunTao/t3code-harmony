/**
 * HTTP adapter: presents the HarmonyOS `rcp` transport (via `NativeHost.request`) as the
 * `fetch`-shaped function `layerRemoteHttpClient` expects.
 *
 * `effect`'s `FetchHttpClient` only duck-types the response it reads (`status`, `ok`, `headers.get`,
 * `text/json/arrayBuffer`, `clone`), the same contract `apps/mobile-nitro`'s `makePrefetchedResponse`
 * relies on. So we build a lightweight Response-shaped object rather than depending on a spec-complete
 * `Response` constructor existing in the VM.
 */

import { layerRemoteHttpClient } from "@t3tools/client-runtime/rpc";
import { getNativeHost, type NativeHeader, type NativeHttpRequest } from "./nativeHost.ts";

/** The subset of `RequestInit` the kernel's HTTP client actually populates. */
interface OhosRequestInit {
  method?: string;
  headers?: unknown;
  body?: unknown;
  signal?: AbortSignal;
}

/** A `Request`-like object produced by effect's HttpApiClient. */
interface RequestLike {
  url: string;
  method?: string;
  headers?: unknown;
  body?: unknown;
}

/** The duck-typed Response `FetchHttpClient` consumes. */
export interface OhosResponse {
  status: number;
  ok: boolean;
  statusText: string;
  url: string;
  redirected: boolean;
  type: string;
  bodyUsed: boolean;
  body: null;
  headers: { get(name: string): string | null };
  clone(): OhosResponse;
  text(): Promise<string>;
  json(): Promise<unknown>;
  arrayBuffer(): Promise<ArrayBuffer>;
}

function headersToPairs(headers: unknown): NativeHeader[] {
  if (headers === undefined || headers === null) return [];
  const pairs: NativeHeader[] = [];
  if (typeof (headers as { entries?: () => IterableIterator<[string, string]> }).entries === "function") {
    for (const [name, value] of (headers as { entries: () => IterableIterator<[string, string]> }).entries()) {
      pairs.push([name, String(value)]);
  }
    return pairs;
  }
  if (Array.isArray(headers)) {
    for (const entry of headers as readonly (readonly [string, string])[]) {
      pairs.push([String(entry[0]), String(entry[1])]);
    }
    return pairs;
  }
  for (const [name, value] of Object.entries(headers as Record<string, unknown>)) {
    pairs.push([name, String(value)]);
  }
  return pairs;
}

function encodeBody(body: unknown): { bodyText?: string; bodyBase64?: string } {
  if (body === undefined || body === null) return {};
  if (typeof body === "string") return { bodyText: body };
  if (body instanceof Uint8Array) return { bodyBase64: bytesToBase64(body) };
  if (body instanceof ArrayBuffer) return { bodyBase64: bytesToBase64(new Uint8Array(body)) };
  // FormData: Phase 0 forwards text fields; binary attachments ride as base64 parts the host splits.
  if (typeof (body as { getBody?: () => unknown }).getBody === "function") {
    const raw = (body as { getBody: () => unknown }).getBody();
    return encodeBody(raw);
  }
  if (typeof body === "object") {
    try {
      return { bodyText: JSON.stringify(body) };
    } catch {
      return { bodyText: String(body) };
    }
  }
  return { bodyText: String(body) };
}

const BASE64_ALPHABET = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/";

function bytesToBase64(bytes: Uint8Array): string {
  let result = "";
  for (let index = 0; index < bytes.length; index += 3) {
    const byte0 = bytes[index] as number;
    const byte1 = index + 1 < bytes.length ? (bytes[index + 1] as number) : -1;
    const byte2 = index + 2 < bytes.length ? (bytes[index + 2] as number) : -1;
    result += BASE64_ALPHABET[byte0 >> 2] as string;
    result += BASE64_ALPHABET[((byte0 & 0x03) << 4) | (byte1 >= 0 ? (byte1 >> 4) : 0)] as string;
    result += byte1 >= 0 ? (BASE64_ALPHABET[((byte1 & 0x0f) << 2) | (byte2 >= 0 ? (byte2 >> 6) : 0)] as string) : "=";
    result += byte2 >= 0 ? (BASE64_ALPHABET[byte2 & 0x3f] as string) : "=";
  }
  return result;
}

function base64ToBytes(base64: string): Uint8Array {
  const clean = base64.replace(/=+$/, "");
  const bytes: number[] = [];
  let buffer = 0;
  let bits = 0;
  for (const char of clean) {
    const value = BASE64_ALPHABET.indexOf(char);
    if (value === -1) continue;
    buffer = (buffer << 6) | value;
    bits += 6;
    if (bits >= 8) {
      bits -= 8;
      bytes.push((buffer >> bits) & 0xff);
    }
  }
  return Uint8Array.from(bytes);
}

function makeResponse(url: string, status: number, headers: NativeHeader[], bodyText: string, bodyBase64?: string): OhosResponse {
  const headerMap = new Map<string, string>();
  for (const [name, value] of headers) headerMap.set(name.toLowerCase(), value);
  const headerView = {
    get(name: string): string | null {
      return headerMap.get(name.toLowerCase()) ?? null;
    },
  };
  let used = false;
  const consume = (): void => {
    if (used) throw new TypeError("Response body has already been consumed.");
    used = true;
  };
  const response: OhosResponse = {
    status,
    ok: status >= 200 && status < 300,
    statusText: "",
    url,
    redirected: false,
    type: "basic",
    get bodyUsed(): boolean {
      return used;
    },
    body: null,
    headers: headerView,
    clone(): OhosResponse {
      if (used) throw new TypeError("Response body has already been consumed.");
      return makeResponse(url, status, headers, bodyText, bodyBase64);
    },
    async text(): Promise<string> {
      consume();
      return bodyText;
    },
    async json(): Promise<unknown> {
      consume();
      return JSON.parse(bodyText);
    },
    async arrayBuffer(): Promise<ArrayBuffer> {
      consume();
      if (bodyBase64 !== undefined) {
        const bytes = base64ToBytes(bodyBase64);
        return bytes.buffer.slice(bytes.byteOffset, bytes.byteOffset + bytes.byteLength);
      }
      const encoded = new TextEncoder().encode(bodyText);
      return encoded.buffer.slice(encoded.byteOffset, encoded.byteOffset + encoded.byteLength);
    },
  };
  return response;
}

/**
 * The `fetch` replacement handed to `layerRemoteHttpClient`. Accepts the same call shapes effect uses:
 * `(urlString, init)`, `(RequestLike)`, or `(urlString)`.
 */
export async function ohosFetch(input: string | RequestLike, init?: OhosRequestInit): Promise<OhosResponse> {
  const host = getNativeHost();
  let url: string;
  let method: string;
  let headers: unknown;
  let body: unknown;
  if (typeof input === "string") {
    url = input;
    method = init?.method ?? "GET";
    headers = init?.headers;
    body = init?.body;
  } else {
    url = input.url;
    method = input.method ?? init?.method ?? "GET";
    headers = input.headers ?? init?.headers;
    body = input.body ?? init?.body;
  }
  const { bodyText, bodyBase64 } = encodeBody(body);
  const request: NativeHttpRequest = {
    url,
    method: method.toUpperCase(),
    headers: headersToPairs(headers),
    ...(bodyText === undefined ? {} : { body: bodyText }),
    ...(bodyBase64 === undefined ? {} : { bodyBase64 }),
    ...(init?.signal === undefined ? {} : { signal: init.signal }),
  };
  const native = await host.request(request);
  return makeResponse(url, native.status, native.headers, native.bodyText, native.bodyBase64);
}

/** The HTTP client layer the connection graph merges, wired to the HarmonyOS transport. */
export const ohosHttpLayer = layerRemoteHttpClient(ohosFetch as unknown as typeof globalThis.fetch);

export { bytesToBase64, base64ToBytes };
