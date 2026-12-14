/**
 * Native Clerk Frontend API client for T3 Connect on HarmonyOS.
 *
 * Faithful TypeScript port of `apps/mobile-nitro/Modules/T3Clerk/android/.../HybridT3Clerk.kt`,
 * communicating directly with `https://clerk.t3.codes/v1/...` via `NativeHost.request` and persisting
 * the Clerk `__client` token in HarmonyOS AssetStore / el2 secure storage.
 *
 * Supports:
 *  - Google OAuth (`oauth_google`) & GitHub OAuth (`oauth_github`) via system browser + deep-link callback
 *  - Email verification code (6-digit OTP) & password sign-in directly inside native ArkUI
 *  - Short-lived `t3-relay` JWT minting with `exp - 30s` caching for `ManagedRelay`
 */

import { getNativeHost, type NativeHeader } from "./nativeHost.ts";

export const CLERK_PUBLISHABLE_KEY = "pk_live_Y2xlcmsudDMuY29kZXMk";
export const CLERK_RELAY_JWT_TEMPLATE = "t3-relay";
export const CLERK_DEFAULT_REDIRECT_URL = "com.t3tools.t3code://callback";

const CLERK_FALLBACK_REDIRECT_URLS: readonly string[] = [
  "com.t3tools.t3code://callback",
  "com.t3tools.t3code://oauth-callback",
  "t3code://app/",
  "https://app.t3.codes",
];

const CLERK_CLIENT_TOKEN_KEY = "t3code.clerk.client_token";

export interface CloudAccountView {
  readonly userId: string;
  readonly email: string;
  readonly name: string;
  readonly imageUrl: string;
}

export interface EmailSignInChallengeView {
  readonly signInId: string;
  readonly strategy: "email_code" | "password" | "complete";
  readonly completed: boolean;
}

export interface OAuthStartResult {
  readonly authUrl: string;
  readonly redirectUrl: string;
}

interface CachedJwt {
  readonly jwt: string;
  readonly expiresAtMs: number;
}

type AccountListener = (account: CloudAccountView | null) => void;

const B64_CHARS = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/";

function decodeBase64Utf8(input: string): string {
  const normalized = input.replace(/-/g, "+").replace(/_/g, "/").replace(/\s+/g, "");
  const clean = normalized.replace(/=+$/, "");
  const bytes: number[] = [];
  let buffer = 0;
  let bits = 0;
  for (let i = 0; i < clean.length; i++) {
    const idx = B64_CHARS.indexOf(clean[i]);
    if (idx < 0) continue;
    buffer = (buffer << 6) | idx;
    bits += 6;
    if (bits >= 8) {
      bits -= 8;
      bytes.push((buffer >> bits) & 0xff);
    }
  }
  return new TextDecoder("utf-8").decode(Uint8Array.from(bytes));
}

export function decodeClerkFrontendApiUrl(publishableKey: string): string {
  const prefix = publishableKey.startsWith("pk_live_")
    ? "pk_live_"
    : publishableKey.startsWith("pk_test_")
      ? "pk_test_"
      : "";
  if (prefix.length === 0) {
    throw new Error("Invalid Clerk publishable key.");
  }
  const encoded = publishableKey.slice(prefix.length);
  const decoded = decodeBase64Utf8(encoded).trim().replace(/\$$/, "");
  if (decoded.length === 0) {
    throw new Error("Could not decode Clerk frontend API host.");
  }
  return `https://${decoded}`;
}

function encodeForm(params: ReadonlyArray<readonly [string, string]>): string {
  return params.map(([k, v]) => `${encodeURIComponent(k)}=${encodeURIComponent(v)}`).join("&");
}

function findHeader(headers: readonly NativeHeader[], name: string): string | null {
  const target = name.toLowerCase();
  for (const [k, v] of headers) {
    if (k.toLowerCase() === target && v.trim().length > 0) {
      return v.trim();
    }
  }
  return null;
}

function extractClerkError(bodyText: string): { code: string; message: string } | null {
  try {
    const parsed = JSON.parse(bodyText) as {
      errors?: Array<{ code?: string; long_message?: string; message?: string }>;
    };
    const first = parsed.errors?.[0];
    if (!first) return null;
    const message =
      (typeof first.long_message === "string" && first.long_message.length > 0
        ? first.long_message
        : first.message) ?? "";
    return {
      code: typeof first.code === "string" ? first.code : "",
      message,
    };
  } catch {
    return null;
  }
}

function parseJwtExpMs(jwt: string): number | null {
  try {
    const parts = jwt.split(".");
    if (parts.length < 2) return null;
    const payload = JSON.parse(decodeBase64Utf8(parts[1])) as { exp?: number };
    return typeof payload.exp === "number" && payload.exp > 0 ? payload.exp * 1000 : null;
  } catch {
    return null;
  }
}

function parseQueryParams(url: string): Record<string, string> {
  const out: Record<string, string> = {};
  const qIndex = url.indexOf("?");
  if (qIndex < 0) return out;
  const hashIndex = url.indexOf("#", qIndex);
  const query = hashIndex >= 0 ? url.slice(qIndex + 1, hashIndex) : url.slice(qIndex + 1);
  for (const part of query.split("&")) {
    if (part.length === 0) continue;
    const eq = part.indexOf("=");
    const rawKey = eq >= 0 ? part.slice(0, eq) : part;
    const rawVal = eq >= 0 ? part.slice(eq + 1) : "";
    try {
      out[decodeURIComponent(rawKey)] = decodeURIComponent(rawVal.replace(/\+/g, " "));
    } catch {
      out[rawKey] = rawVal;
    }
  }
  return out;
}

class OhosClerkClient {
  private readonly fapiBaseUrl: string;
  private clientToken: string | null = null;
  private sessionId: string | null = null;
  private account: CloudAccountView | null = null;
  private loaded = false;
  private initPromise: Promise<CloudAccountView | null> | null = null;
  private readonly tokenCache = new Map<string, CachedJwt>();
  private readonly listeners = new Set<AccountListener>();

  constructor(publishableKey: string) {
    this.fapiBaseUrl = decodeClerkFrontendApiUrl(publishableKey);
  }

  isLoaded(): boolean {
    return this.loaded;
  }

  getAccount(): CloudAccountView | null {
    return this.account;
  }

  onChange(listener: AccountListener): () => void {
    this.listeners.add(listener);
    return () => {
      this.listeners.delete(listener);
    };
  }

  private emitChange(): void {
    const snapshot = this.account;
    for (const listener of this.listeners) {
      try {
        listener(snapshot);
      } catch {
        // isolate subscriber errors
      }
    }
  }

  /** Restore a stored Clerk session on startup; safe to call multiple times. */
  restoreSession(): Promise<CloudAccountView | null> {
    if (this.initPromise !== null) return this.initPromise;
    this.initPromise = this.doRestoreSession().finally(() => {
      this.loaded = true;
      this.emitChange();
    });
    return this.initPromise;
  }

  private async doRestoreSession(): Promise<CloudAccountView | null> {
    const host = getNativeHost();
    try {
      const stored = await host.getSecureItem(CLERK_CLIENT_TOKEN_KEY);
      if (stored !== undefined && stored.trim().length > 0) {
        this.clientToken = stored.trim();
        await this.refreshClient();
      } else {
        this.clearMemory();
      }
    } catch (error) {
      host.log("warn", `Clerk session restore failed (keeping token for offline retry): ${String(error)}`);
    }
    return this.account;
  }

  /** Fetch a short-lived JWT for the requested template (default `"t3-relay"`). */
  async getToken(template: string = CLERK_RELAY_JWT_TEMPLATE): Promise<string | null> {
    if (!this.loaded) {
      await this.restoreSession().catch(() => null);
    }
    if (this.sessionId === null) return null;

    const now = Date.now();
    const cached = this.tokenCache.get(template);
    if (cached !== undefined && cached.expiresAtMs - 30_000 > now) {
      return cached.jwt;
    }

    const path =
      template.trim().length === 0
        ? `${this.fapiBaseUrl}/v1/client/sessions/${encodeURIComponent(this.sessionId)}/tokens?_is_native=true`
        : `${this.fapiBaseUrl}/v1/client/sessions/${encodeURIComponent(this.sessionId)}/tokens/${encodeURIComponent(template)}?_is_native=true`;

    const resp = await this.sendRequest("POST", path, undefined);
    if (resp.status === 401 || resp.status === 404) {
      await this.clearCompletely();
      return null;
    }
    if (resp.status < 200 || resp.status >= 300) {
      const err = extractClerkError(resp.bodyText);
      throw new Error(err?.message || `Failed to fetch Clerk token (${resp.status})`);
    }
    const parsed = JSON.parse(resp.bodyText) as { jwt?: string };
    const jwt = typeof parsed.jwt === "string" && parsed.jwt.length > 0 ? parsed.jwt : null;
    if (jwt === null) return null;

    const expMs = parseJwtExpMs(jwt) ?? now + 55_000;
    this.tokenCache.set(template, { jwt, expiresAtMs: expMs });
    return jwt;
  }

  /**
   * Initiate native OAuth (`oauth_google` or `oauth_github`).
   * Tries the official registered T3 Code callback redirect URL first (`com.t3tools.t3code://callback`),
   * gracefully falling back if Clerk's redirect allowlist differs.
   */
  async beginOAuth(
    strategy: "oauth_google" | "oauth_github",
    preferredRedirectUrl?: string,
  ): Promise<OAuthStartResult> {
    const candidates =
      preferredRedirectUrl && preferredRedirectUrl.trim().length > 0
        ? [preferredRedirectUrl.trim()]
        : CLERK_FALLBACK_REDIRECT_URLS;

    let lastError = "Could not start OAuth sign-in.";
    for (const redirectUrl of candidates) {
      const form = encodeForm([
        ["strategy", strategy],
        ["redirect_url", redirectUrl],
        ["action_complete_redirect_url", redirectUrl],
      ]);
      const resp = await this.sendRequest("POST", `${this.fapiBaseUrl}/v1/client/sign_ins?_is_native=true`, form);
      if (resp.status >= 200 && resp.status < 300) {
        const root = JSON.parse(resp.bodyText) as {
          response?: { first_factor_verification?: { external_verification_redirect_url?: string } };
          first_factor_verification?: { external_verification_redirect_url?: string };
        };
        const responseObj = root.response ?? root;
        const authUrl = responseObj.first_factor_verification?.external_verification_redirect_url ?? "";
        if (authUrl.length > 0) {
          return { authUrl, redirectUrl };
        }
        throw new Error("Clerk did not return an OAuth redirect URL.");
      }

      const err = extractClerkError(resp.bodyText);
      lastError = err?.message || `OAuth start failed (${resp.status})`;
      // Only try next redirect URL candidate on redirect URI mismatch; stop immediately on 429/network/other errors.
      if (err?.code !== "resource_missmatch" && !lastError.toLowerCase().includes("redirect url")) {
        throw new Error(lastError);
      }
    }
    throw new Error(lastError);
  }

  /** Complete an OAuth deep-link callback URL returned by the browser. */
  async completeOAuthCallback(callbackUrl: string): Promise<CloudAccountView> {
    const params = parseQueryParams(callbackUrl);
    const rotatingToken = params["rotating_token_nonce"] ?? "";
    const createdSessionId = params["created_session_id"] ?? "";

    if (rotatingToken.length > 0) {
      const form = encodeForm([["rotating_token_nonce", rotatingToken]]);
      await this.sendRequest("POST", `${this.fapiBaseUrl}/v1/client/sign_ins?_is_native=true`, form).catch(
        () => undefined,
      );
    }

    await this.refreshClient();

    if (this.sessionId === null && createdSessionId.length > 0) {
      await this.sendRequest(
        "POST",
        `${this.fapiBaseUrl}/v1/client/sessions/${encodeURIComponent(createdSessionId)}/touch?_is_native=true`,
        undefined,
      ).catch(() => undefined);
      await this.refreshClient();
    }

    if (this.sessionId === null) {
      // Handle OAuth transfer to sign-up for a brand-new account.
      const resp = await this.sendRequest(
        "POST",
        `${this.fapiBaseUrl}/v1/client/sign_ups?_is_native=true`,
        encodeForm([["transfer", "true"]]),
      ).catch(() => null);
      if (resp !== null && resp.status >= 200 && resp.status < 300) {
        try {
          const parsed = JSON.parse(resp.bodyText) as { client?: Record<string, unknown> };
          if (parsed.client !== undefined) {
            this.applyClientJson(parsed.client);
          }
        } catch {
          // ignore
        }
      }
      if (this.sessionId === null) {
        await this.refreshClient();
      }
    }

    if (this.account === null) {
      throw new Error("OAuth completed, but Clerk did not establish an active session.");
    }
    this.emitChange();
    return this.account;
  }

  /** Start native email sign-in (prepares 6-digit email OTP or detects password factor). */
  async startEmailSignIn(email: string): Promise<EmailSignInChallengeView> {
    const trimmed = email.trim();
    if (trimmed.length === 0) {
      throw new Error("Enter your email address.");
    }
    const resp = await this.sendRequest(
      "POST",
      `${this.fapiBaseUrl}/v1/client/sign_ins?_is_native=true`,
      encodeForm([["identifier", trimmed]]),
    );
    if (resp.status < 200 || resp.status >= 300) {
      const err = extractClerkError(resp.bodyText);
      throw new Error(err?.message || `Email sign-in failed (${resp.status})`);
    }
    const root = JSON.parse(resp.bodyText) as {
      client?: Record<string, unknown>;
      response?: {
        id?: string;
        status?: string;
        supported_first_factors?: Array<{ strategy?: string; email_address_id?: string }>;
      };
    };
    if (root.client !== undefined) {
      this.applyClientJson(root.client);
    }
    const responseObj = root.response ?? {};
    const signInId = responseObj.id ?? "";
    if (responseObj.status === "complete") {
      this.emitChange();
      return { signInId, strategy: "complete", completed: true };
    }

    const factors = responseObj.supported_first_factors ?? [];
    let emailAddressId = "";
    let hasPassword = false;
    for (const f of factors) {
      if (f.strategy === "email_code" && typeof f.email_address_id === "string") {
        emailAddressId = f.email_address_id;
      } else if (f.strategy === "password") {
        hasPassword = true;
      }
    }

    if (emailAddressId.length > 0) {
      const prepResp = await this.sendRequest(
        "POST",
        `${this.fapiBaseUrl}/v1/client/sign_ins/${encodeURIComponent(signInId)}/prepare_first_factor?_is_native=true`,
        encodeForm([
          ["strategy", "email_code"],
          ["email_address_id", emailAddressId],
        ]),
      );
      if (prepResp.status < 200 || prepResp.status >= 300) {
        const err = extractClerkError(prepResp.bodyText);
        throw new Error(err?.message || "Could not send verification code.");
      }
      return { signInId, strategy: "email_code", completed: false };
    }

    if (hasPassword) {
      return { signInId, strategy: "password", completed: false };
    }

    throw new Error("Please sign in with Google or GitHub for this account.");
  }

  /** Complete native email OTP or password sign-in. */
  async attemptEmailFirstFactor(
    signInId: string,
    strategy: string,
    secret: string,
  ): Promise<CloudAccountView> {
    const trimmed = secret.trim();
    if (trimmed.length === 0) {
      throw new Error(strategy === "password" ? "Enter your password." : "Enter the 6-digit verification code.");
    }
    const params: Array<readonly [string, string]> = [
      ["strategy", strategy],
      [strategy === "password" ? "password" : "code", trimmed],
    ];
    const resp = await this.sendRequest(
      "POST",
      `${this.fapiBaseUrl}/v1/client/sign_ins/${encodeURIComponent(signInId)}/attempt_first_factor?_is_native=true`,
      encodeForm(params),
    );
    if (resp.status < 200 || resp.status >= 300) {
      const err = extractClerkError(resp.bodyText);
      throw new Error(err?.message || `Verification failed (${resp.status})`);
    }
    const root = JSON.parse(resp.bodyText) as { client?: Record<string, unknown> };
    if (root.client !== undefined) {
      this.applyClientJson(root.client);
    }
    if (this.sessionId === null) {
      await this.refreshClient();
    }
    if (this.account === null) {
      throw new Error("Verification succeeded, but additional sign-in steps are required.");
    }
    this.emitChange();
    return this.account;
  }

  /** End the remote Clerk session and purge local credentials. */
  async signOut(): Promise<void> {
    const sid = this.sessionId;
    if (sid !== null && this.clientToken !== null && this.clientToken.length > 0) {
      await this.sendRequest(
        "DELETE",
        `${this.fapiBaseUrl}/v1/client/sessions/${encodeURIComponent(sid)}?_is_native=true`,
        undefined,
      ).catch(() => undefined);
    }
    await this.clearCompletely();
    this.emitChange();
  }

  private async refreshClient(): Promise<void> {
    const resp = await this.sendRequest("GET", `${this.fapiBaseUrl}/v1/client?_is_native=true`, undefined);
    if (resp.status === 401) {
      await this.clearCompletely();
      return;
    }
    if (resp.status < 200 || resp.status >= 300) {
      return;
    }
    const root = JSON.parse(resp.bodyText) as { response?: Record<string, unknown> };
    this.applyClientJson(root.response ?? (root as Record<string, unknown>));
  }

  private applyClientJson(client: Record<string, unknown> | undefined): void {
    if (!client || typeof client !== "object") return;
    const lastActiveId = typeof client["last_active_session_id"] === "string" ? client["last_active_session_id"] : "";
    const sessions = Array.isArray(client["sessions"]) ? (client["sessions"] as Array<Record<string, unknown>>) : [];

    let chosen: Record<string, unknown> | null = null;
    for (const s of sessions) {
      if (s["status"] !== "active") continue;
      if (s["id"] === lastActiveId) {
        chosen = s;
        break;
      }
      if (chosen === null) chosen = s;
    }

    if (chosen === null) {
      this.clearMemory();
      return;
    }

    const sessionId = typeof chosen["id"] === "string" ? chosen["id"] : "";
    const userObj =
      chosen["user"] !== null && typeof chosen["user"] === "object"
        ? (chosen["user"] as Record<string, unknown>)
        : null;
    const userId = userObj !== null && typeof userObj["id"] === "string" ? userObj["id"] : "";
    if (sessionId.length === 0 || userId.length === 0 || userObj === null) {
      this.clearMemory();
      return;
    }

    const primaryEmailId = typeof userObj["primary_email_address_id"] === "string" ? userObj["primary_email_address_id"] : "";
    const emails = Array.isArray(userObj["email_addresses"])
      ? (userObj["email_addresses"] as Array<Record<string, unknown>>)
      : [];
    let email = "";
    for (const item of emails) {
      const addr = typeof item["email_address"] === "string" ? item["email_address"] : "";
      if (addr.length === 0) continue;
      if (item["id"] === primaryEmailId) {
        email = addr;
        break;
      }
      if (email.length === 0) email = addr;
    }

    const firstName = typeof userObj["first_name"] === "string" ? userObj["first_name"] : "";
    const lastName = typeof userObj["last_name"] === "string" ? userObj["last_name"] : "";
    const fullName = `${firstName} ${lastName}`.trim();
    const username = typeof userObj["username"] === "string" ? userObj["username"] : "";
    const imageUrl = typeof userObj["image_url"] === "string" ? userObj["image_url"] : "";

    this.sessionId = sessionId;
    this.account = {
      userId,
      email,
      name: fullName.length > 0 ? fullName : username.length > 0 ? username : email,
      imageUrl,
    };
  }

  private async sendRequest(
    method: "GET" | "POST" | "DELETE",
    url: string,
    formBody: string | undefined,
  ): Promise<{ status: number; bodyText: string }> {
    const host = getNativeHost();
    const headers: NativeHeader[] = [
      ["Accept", "application/json"],
      ["x-mobile", "1"],
    ];
    if (formBody !== undefined && formBody.length > 0) {
      headers.push(["Content-Type", "application/x-www-form-urlencoded"]);
    }
    if (this.clientToken !== null && this.clientToken.length > 0) {
      headers.push(["Authorization", this.clientToken]);
    }

    const resp = await host.request({
      url,
      method,
      headers,
      ...(formBody !== undefined && formBody.length > 0 ? { body: formBody } : {}),
    });

    const nextAuth = findHeader(resp.headers, "authorization");
    if (nextAuth !== null && nextAuth !== this.clientToken) {
      this.clientToken = nextAuth;
      await host.setSecureItem(CLERK_CLIENT_TOKEN_KEY, nextAuth).catch(() => undefined);
    }
    return { status: resp.status, bodyText: resp.bodyText };
  }

  private clearMemory(): void {
    this.sessionId = null;
    this.account = null;
    this.tokenCache.clear();
  }

  private async clearCompletely(): Promise<void> {
    this.clientToken = null;
    this.clearMemory();
    await getNativeHost().removeSecureItem(CLERK_CLIENT_TOKEN_KEY).catch(() => undefined);
  }
}

export const ohosClerk = new OhosClerkClient(CLERK_PUBLISHABLE_KEY);
