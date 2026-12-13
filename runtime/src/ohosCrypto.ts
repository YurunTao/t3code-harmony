/**
 * Crypto adapter: backs effect's `SecureRandom` and `Digest` services with the HarmonyOS
 * cryptoFramework via the native host. The ArkTS VM has no WebCrypto, so effect's built-in layers
 * cannot be used — this is the same reason `apps/mobile-nitro/src/platform/crypto.ts` exists.
 */

import * as Digest from "effect/crypto/Digest";
import * as SecureRandom from "effect/crypto/SecureRandom";
import * as Effect from "effect/Effect";
import * as Hex from "effect/encoding/Hex";
import * as Layer from "effect/Layer";
import { getNativeHost } from "./nativeHost.ts";

const digest = (algorithm: Digest.Algorithm, data: Uint8Array): Effect.Effect<Uint8Array> =>
  Effect.sync(() => {
    const host = getNativeHost();
    return new Uint8Array(host.digest(algorithm.name, data));
  });

/** The crypto services layer the connection graph merges. */
export const ohosCryptoLayer: Layer.Layer<SecureRandom.SecureRandom | Digest.Digest> = Layer.mergeAll(
  Layer.succeed(
    SecureRandom.SecureRandom,
    SecureRandom.make((length: number) => new Uint8Array(getNativeHost().randomBytes(length))),
  ),
  Layer.succeed(
    Digest.Digest,
    Digest.Digest.of({
      digest,
      digestHex: Effect.fn("Digest.Digest.digestHex")((algorithm: Digest.Algorithm, data: Uint8Array) =>
        Effect.map(digest(algorithm, data), Hex.encode),
      ),
    }),
  ),
);
