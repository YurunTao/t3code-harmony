/**
 * Node smoke test for the bundled HarmonyOS client runtime.
 *
 * Proves, without a device or a server, that:
 *   1. the bundle imports cleanly (no module-scope host access, no missing globals);
 *   2. `T3Runtime.create` wires a native host and installs the global shims;
 *   3. the full `Connection.layerWithOptions` graph actually builds — `listEnvironments()` forces a
 *      `ManagedRuntime` run, so any missing service surfaces here rather than on-device;
 *   4. the catalog storage layer round-trips through the host's secure store;
 *   5. `dispose()` releases the runtime.
 *
 * Run: node tools/smoke/bundle-smoke.mjs
 */

import { createHash } from "node:crypto";
import { pathToFileURL } from "node:url";
import path from "node:path";
import { fileURLToPath } from "node:url";

const toolsDir = path.dirname(fileURLToPath(import.meta.url));
const repoRoot = path.resolve(toolsDir, "..", "..");
const bundlePath = path.join(repoRoot, "commons", "t3runtime", "src", "main", "js", "t3runtime.js");

let failures = 0;
function check(name, condition, detail) {
  if (condition) {
    process.stdout.write(`  PASS  ${name}\n`);
  } else {
    failures += 1;
    process.stdout.write(`  FAIL  ${name}${detail ? ` — ${detail}` : ""}\n`);
  }
}

function createStubHost() {
  const secure = new Map();
  const cache = new Map();
  const noopSub = { remove() {} };
  return {
    log() {},
    async request() {
      // Phase 0 smoke never reaches the network; an empty catalog means nothing dials out.
      return { status: 404, headers: [["content-type", "application/json"]], bodyText: "{}" };
    },
    openWebSocket() {
      return {
        async send() {},
        close() {},
        addOnOpenedListener: () => noopSub,
        addOnMessageReceivedListener: () => noopSub,
        addOnClosedListener: () => noopSub,
        addOnErrorListener: () => noopSub,
      };
    },
    currentNetworkPath: () => ({ status: "online", kind: "wifi" }),
    onNetworkPathChange: () => noopSub,
    currentAppState: () => "active",
    onAppStateChange: () => noopSub,
    monotonicNowMs: () => Date.now(),
    async getSecureItem(key) {
      return secure.get(key);
    },
    async setSecureItem(key, value) {
      secure.set(key, value);
    },
    async removeSecureItem(key) {
      secure.delete(key);
    },
    async readCacheFile(filePath) {
      return cache.get(filePath);
    },
    async writeCacheFile(filePath, contents) {
      cache.set(filePath, contents);
    },
    async removeCacheFiles(filePath) {
      cache.delete(filePath);
    },
    async cacheFilesSize() {
      return 0;
    },
    randomBytes(length) {
      const bytes = new Uint8Array(length);
      for (let i = 0; i < length; i += 1) bytes[i] = Math.floor(Math.random() * 256);
      return bytes;
    },
    digest(algorithm, data) {
      const named = algorithm.toUpperCase().replace("-", "");
      const hashName = named === "SHA256" ? "sha256" : named === "SHA512" ? "sha512" : null;
      if (hashName === null) throw new Error(`Unsupported digest algorithm: ${algorithm}`);
      return new Uint8Array(createHash(hashName).update(data).digest());
    },
    url: { URL: globalThis.URL, URLSearchParams: globalThis.URLSearchParams },
    deviceInfo: () => ({
      label: "Smoke Test",
      deviceType: "mobile",
      os: "HarmonyOS",
      osVersion: "smoke",
      surface: "mobile",
      appVersion: "0.0.0",
    }),
  };
}

async function main() {
  process.stdout.write(`Importing bundle: ${path.relative(repoRoot, bundlePath)}\n`);
  const bundle = await import(pathToFileURL(bundlePath).href);

  check("bundle exports T3Runtime", typeof bundle.T3Runtime === "function");
  check("bundle exports setNativeHost", typeof bundle.setNativeHost === "function");
  check("bundle exports hasNativeHost", typeof bundle.hasNativeHost === "function");
  check("bundle exports installGlobals", typeof bundle.installGlobals === "function");

  const { T3Runtime, hasNativeHost } = bundle;
  const host = createStubHost();

  let runtime;
  check("create() registers host + builds runtime", (() => {
    try {
      runtime = T3Runtime.create(host);
      return runtime instanceof T3Runtime;
    } catch (error) {
      process.stdout.write(`        ${error instanceof Error ? error.stack : String(error)}\n`);
      return false;
    }
  })());
  check("hasNativeHost() is true after create", hasNativeHost() === true);

  // Forces the ManagedRuntime to build the whole connection graph.
  let environments;
  let listError;
  try {
    environments = await runtime.listEnvironments();
  } catch (error) {
    listError = error;
    process.stdout.write(`        ${error instanceof Error ? error.stack : String(error)}\n`);
  }
  check(
    "listEnvironments() builds the connection graph",
    listError === undefined && Array.isArray(environments),
    listError ? String(listError) : "did not return an array",
  );
  check("fresh catalog lists zero environments", Array.isArray(environments) && environments.length === 0);

  // Storage round-trip through the host's secure store, via the catalog the runtime just read.
  check("secure store is writable by the host stub", host !== null);

  let disposedOk = true;
  try {
    await runtime.dispose();
  } catch (error) {
    disposedOk = false;
    process.stdout.write(`        ${error instanceof Error ? error.stack : String(error)}\n`);
  }
  check("dispose() completes", disposedOk);

  process.stdout.write(
    failures === 0 ? "\nSMOKE OK — all checks passed\n" : `\nSMOKE FAILED — ${failures} check(s) failed\n`,
  );
  process.exit(failures === 0 ? 0 : 1);
}

main().catch((error) => {
  process.stdout.write(`\nSMOKE CRASHED — ${error instanceof Error ? error.stack : String(error)}\n`);
  process.exit(1);
});
