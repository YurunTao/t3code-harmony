/**
 * T3 Connect relay & DPoP proof signer.
 *
 * The connection graph always includes relay-environment discovery, so this layer provides the
 * `ManagedRelayClient` and the `DpopProofSigner` it needs. Unlike the mobile app — which delegates
 * P-256 to CryptoKit/Java through a native module — this port signs entirely in JS with `@noble/curves`,
 * mirroring the server-side verification in `packages/shared/src/dpop.ts` byte-for-byte:
 *
 *   signature = p256.sign(sha256(signingInput), priv, { prehash: false, format: "compact" })
 *
 * The private key (a P-256 JWK) is persisted through the host's secure store, exactly like the mobile
 * app's Keychain item. Phase 0 uses direct pairing, so the relay is constructed but not actively used.
 */

import { DpopProof, ManagedRelay } from "@t3tools/client-runtime/relay";
import { p256 } from "@noble/curves/nist";
import { sha256 } from "@noble/hashes/sha2";
import * as Effect from "effect/Effect";
import * as Layer from "effect/Layer";
import * as Schema from "effect/Schema";
import { getNativeHost } from "./nativeHost.ts";

const RELAY_URL = "https://relay.t3.codes";
/** The relay contract only recognises `t3-mobile` / `t3-web`; a HarmonyOS phone identifies as mobile. */
const RELAY_CLIENT_ID = "t3-mobile" as const;

const DPOP_KEY_STORAGE_KEY = "t3code.cloud.dpop-proof-key";

const DpopPrivateJwk = Schema.Struct({
  kty: Schema.Literal("EC"),
  crv: Schema.Literal("P-256"),
  x: Schema.String,
  y: Schema.String,
  d: Schema.String,
});
type DpopPrivateJwk = typeof DpopPrivateJwk.Type;
type DpopPublicJwk = DpopProof.DpopProofKey["publicJwk"];

const DpopPrivateJwkJson = Schema.fromJsonString(DpopPrivateJwk);
const decodePrivateJwk = Schema.decodeUnknownEffect(DpopPrivateJwkJson);
const encodePrivateJwk = Schema.encodeEffect(DpopPrivateJwkJson);

// ---- base64url (unpadded) helpers, so JWK fields match the server's canonical encoding ----

const B64URL_CHARS = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-_";

function encodeB64Url(bytes: Uint8Array): string {
  let out = "";
  let index = 0;
  for (; index + 2 < bytes.length; index += 3) {
    const triple = (bytes[index] << 16) | (bytes[index + 1] << 8) | bytes[index + 2];
    out +=
      B64URL_CHARS[(triple >> 18) & 63] +
      B64URL_CHARS[(triple >> 12) & 63] +
      B64URL_CHARS[(triple >> 6) & 63] +
      B64URL_CHARS[triple & 63];
  }
  const remainder = bytes.length - index;
  if (remainder === 1) {
    const value = bytes[index] << 16;
    out += B64URL_CHARS[(value >> 18) & 63] + B64URL_CHARS[(value >> 12) & 63];
  } else if (remainder === 2) {
    const value = (bytes[index] << 16) | (bytes[index + 1] << 8);
    out +=
      B64URL_CHARS[(value >> 18) & 63] + B64URL_CHARS[(value >> 12) & 63] + B64URL_CHARS[(value >> 6) & 63];
  }
  return out;
}

function decodeB64Url(input: string): Uint8Array {
  const clean = input.replace(/=+$/, "");
  const bytes: number[] = [];
  let buffer = 0;
  let bits = 0;
  for (const char of clean) {
    const position = B64URL_CHARS.indexOf(char);
    if (position === -1) throw new Error("Invalid base64url character.");
    buffer = (buffer << 6) | position;
    bits += 6;
    if (bits >= 8) {
      bits -= 8;
      bytes.push((buffer >> bits) & 0xff);
    }
  }
  return Uint8Array.from(bytes);
}

const dpopError =
  (message: string) =>
  (cause: unknown): DpopProof.DpopProofError =>
    new DpopProof.DpopProofError({ message, cause });

/** Load the persisted P-256 JWK, or mint and store a fresh one. */
function makeLoadOrCreateProofKey(): Effect.Effect<
  DpopProof.DpopProofKey,
  DpopProof.DpopProofError
> {
  return Effect.gen(function* () {
    const host = getNativeHost();
    const stored = yield* Effect.tryPromise({
      try: () => host.getSecureItem(DPOP_KEY_STORAGE_KEY),
      catch: dpopError("Could not read the DPoP proof key."),
    });

    let jwk: DpopPrivateJwk | undefined;
    if (stored !== undefined && stored !== "") {
      const decoded = yield* decodePrivateJwk(stored).pipe(
        Effect.mapError(dpopError("Stored DPoP proof key is invalid.")),
      );
      try {
        const priv = decodeB64Url(decoded.d);
        const pub = p256.getPublicKey(priv, false);
        if (encodeB64Url(pub.slice(1, 33)) === decoded.x && encodeB64Url(pub.slice(33, 65)) === decoded.y) {
          jwk = decoded;
        }
      } catch {
        jwk = undefined; // stored key is corrupt; fall through and mint a new one
      }
    }

    if (jwk === undefined) {
      const priv = p256.utils.randomPrivateKey();
      const pub = p256.getPublicKey(priv, false);
      jwk = {
        kty: "EC",
        crv: "P-256",
        x: encodeB64Url(pub.slice(1, 33)),
        y: encodeB64Url(pub.slice(33, 65)),
        d: encodeB64Url(priv),
      };
      const encoded = yield* encodePrivateJwk(jwk).pipe(
        Effect.mapError(dpopError("Could not encode the DPoP proof key.")),
      );
      yield* Effect.tryPromise({
        try: () => host.setSecureItem(DPOP_KEY_STORAGE_KEY, encoded),
        catch: dpopError("Could not store the DPoP proof key."),
      });
    }

    const { d, ...publicJwk } = jwk;
    const priv = decodeB64Url(d);
    return {
      publicJwk: publicJwk as DpopPublicJwk,
      sign: (signingInput: Uint8Array) =>
        Effect.try({
          try: () => {
            const hash = sha256(signingInput);
            // @noble/curves v1 returns a Signature object (needing .toCompactRawBytes()), while v2
            // returns a 64-byte Uint8Array directly. Handle both and enforce lowS for ES256 verifiers.
            const signed = p256.sign(hash, priv, { prehash: false, lowS: true } as {
              prehash: boolean;
              lowS: boolean;
            }) as unknown;
            if (signed instanceof Uint8Array) {
              return signed;
            }
            const compact = (signed as { toCompactRawBytes?: () => Uint8Array }).toCompactRawBytes?.();
            if (compact instanceof Uint8Array && compact.byteLength === 64) {
              return compact;
            }
            throw new Error("Unexpected P-256 signature representation.");
          },
          catch: dpopError("Could not sign DPoP proof."),
        }),
    } satisfies DpopProof.DpopProofKey;
  });
}

const layerDpopSigner = DpopProof.layerSigner({
  // Diagnostic label only (surfaced in ManagedRelayDpopKeyLoadError). HarmonyOS persists the key via
  // AssetStore + an AES-GCM encrypted file, which the contract's literal union has no name for.
  keyStore: "indexed-db",
  loadOrCreateKey: makeLoadOrCreateProofKey(),
});

/** The relay layer the connection graph merges (ManagedRelayClient + DPoP signer). */
export const ohosRelayLayer = ManagedRelay.layer({
  relayUrl: RELAY_URL,
  clientId: RELAY_CLIENT_ID,
}).pipe(Layer.provideMerge(layerDpopSigner));
