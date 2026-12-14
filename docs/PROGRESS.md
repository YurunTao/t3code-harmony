# Progress Log

Detailed, per-task record of the HarmonyOS port. The README covers the overview; this file tracks what is
done, what is pending, and — critically — the assumptions that **must be confirmed on a device (Gate 0)**
because they could not be validated offline.

---

## Current status

| Layer | State | Verified? |
| --- | --- | --- |
| Bundle pipeline (`tools/`, `runtime/src`) | **Done** — `t3runtime.js` (3.4 MB) bundles the full client-runtime graph | ✅ Node smoke test |
| Native host contract + 6 adapters + relay | **Done** | ✅ smoke (graph builds, graceful rejects) |
| `T3Runtime` facade v2 (shell / commands / thread snapshots) | **Done** | ✅ smoke (full API, connection graph) |
| Theme tokens (hex `t3-code` light/dark from bundle) | **Done** | ✅ bundle export |
| ArkTS native host (`HarmonyNativeHost.ets`) | **SDK API 26 verified** | ✅ `hvigorw assembleHap` (runtime pending emulator/device) |
| ArkTS store layer (theme / models / stores) | **SDK API 26 verified** | ✅ `hvigorw assembleHap` |
| `uikit` HAR (breakpoints + WorkspaceShell) | **SDK API 26 verified** | ✅ `hvigorw assembleHap` |
| entry root page + `EntryAbility` window/theme wiring | **SDK API 26 verified** | ✅ `hvigorw assembleHap` (`entry-default-unsigned.hap`, 7.8 MB) |
| Feature HARs (chats/workspace/forge) extracted as modules | Not started (UI currently lives in the entry root page) | — |
| Phase 2–4 (diff/git/terminal/preview, PR/issues/usage, system kits) | Not started | — |

**The honest boundary:** everything under `runtime/`, `tools/`, the ES2021 `t3runtime.js` bundle, and all ArkTS
modules (`t3runtime`, `uikit`, `entry`) now compile cleanly through DevEco Studio 26.0.1 (`hvigorw 6.26.22` +
HarmonyOS SDK API 26 + `es2abc`) into `entry-default-unsigned.hap` (0 errors) AND pass the Node smoke test.
What remains for Gate 0 is **runtime execution** on an emulator (`Mate 90 Pro` / `Mate X8` / `MatePad Pro 13` /
`MateBook Pro`) or signed device against a live `t3` server.

---

## Phase 0 — Bundle pipeline, native host, skeleton  ✅ complete (offline-validated)

### Bundling (`tools/`, `runtime/`)

- [x] `tools/bundle-client-runtime.mjs` — esbuild bundles `runtime/src/entry.ts` into one ESM file.
      Resolves `@t3tools/*` from the sibling `t3code-check` checkout via junctions in `tools/node_modules`
      plus esbuild `nodePaths`; bundles `effect`, `gt-i18n`, `@noble/curves`, `@noble/hashes`.
- [x] Junctions for all 34 `@t3tools/*` packages created (`contracts`, `shared`, `client-runtime`,
      `provider-*`, `source-control-*`, …). Only those reachable from the entry are pulled into the bundle.
- [x] `runtime/src/nativeHost.ts` — the `NativeHost` contract: the single platform surface (~20 methods).
- [x] Six adapters under `Connection.layerWithOptions`:
      - `ohosWebSocket.ts` — port of mobile-nitro's `Connection` state machine (serialized outbox,
        send-timeout, early-frame buffering, error-before-close ordering), driven by `NativeSocketBridge`.
      - `ohosHttp.ts` — `fetch`-shaped function over the host's transport; duck-typed `Response`.
      - `ohosCrypto.ts` — `SecureRandom` + `Digest` backed by the host.
      - `ohosStorage.ts` — the connection catalog (targets/profiles/credentials/DPoP tokens) as one
        secure item, in-memory cached, written under a semaphore.
      - `ohosCache.ts` — shell / thread / server-config / query snapshots as el2 files (atomic write).
      - `ohosPlatform.ts` — connectivity, wakeups (app-state + network-path), client capabilities,
        platform connection source.
      - `ohosRelay.ts` — `ManagedRelay` + a pure-JS DPoP signer (`@noble/curves` P-256, ES256 compact,
        `prehash: false` over `sha256(signingInput)` — matches `packages/shared/src/dpop.ts`).
- [x] `runtime/src/ohosHostLayer.ts` — assembles the adapters + `ShellSnapshotLoader` under
      `Connection.layerWithOptions({ directWebSocketHeaders: true, pingInterval: "10 seconds", … })`.
- [x] `runtime/src/runtime.ts` — `T3Runtime` facade over `ManagedRuntime`; `create/registerPairing/
      listEnvironments/watchEnvironments/dispose`.
- [x] `tools/smoke/bundle-smoke.mjs` — **passes**: the bundle imports cleanly, `T3Runtime.create` wires a
      stub host, and `listEnvironments()` forces the full connection graph to build and run offline. This
      proves no service is missing from the layer assembly.

### HarmonyOS skeleton (`AppScope/`, `products/`, `commons/t3runtime/`)

- [x] Root hvigor project: `build-profile.json5`, `oh-package.json5`, `hvigorfile.ts`,
      `hvigor/hvigor-config.json5`.
- [x] `AppScope/app.json5` + resources (bundleName `com.t3code.harmony`, placeholder icon).
- [x] `commons/t3runtime` HAR: `oh-package.json5`, `build-profile.json5`, `hvigorfile.ts`, `Index.ets`,
      `src/main/js/t3runtime.d.ts` (types for the bundle).
- [x] `HarmonyNativeHost.ets` — `NativeHost` on HarmonyOS kits (hilog, `@ohos.net.http`, `webSocket`,
      AssetStore, `@ohos.file.fs`, cryptoFramework, `@ohos.url`, deviceInfo, systemDateTime).
- [x] `T3RuntimeClient.ets` (singleton facade) + `AppStateManager.ets` (foreground/background source).
- [x] `products/entry` HAP: `module.json5` (INTERNET + GET_NETWORK_INFO permissions, `t3code://pair`
      deeplink, phone/tablet/2in1 device types), `EntryAbility.ets`, `pages/Index.ets` (Phase 0 debug
      page), resources, placeholder icons.
- [x] `tools/generate-icons.mjs` — dependency-free PNG generator for the placeholder icons.

---

## Gate 0 — compile pass ✅ done; runtime verification pending on emulator/device

Compile-time SDK API 26 checks (all fixed and verified via `hvigorw assembleHap --no-daemon`):
- [x] **JS↔ArkTS interop + `es2abc`**: `t3runtime.js` lowered to `target: "es2021"` so `es2abc` does not misparse
      ES2022 bare `get;`/`set;` class field declarations; `ohosUrlShim.js` wraps `@ohos.url` cleanly for ArkTS.
- [x] **Module schema**: added `module.json5` (`type: "har"`) for `t3runtime` & `uikit`, removed invalid module-level
      `strictMode` / HAP `byteCodeHar`, set `targetSdkVersion: "26.0.1"`.
- [x] **SDK API 26 signatures in `HarmonyNativeHost.ets`**: fixed `webSocket` 2-arg `AsyncCallback` listeners &
      `WebSocketCloseOptions` & `{ header }` connect, `http` `response.header`, `connection.getDefaultNetSync()` +
      `NetBearType` (Wi-Fi/cellular/ethernet), `systemDateTime.getUptime(STARTUP, false)`, `@kit.AssetStoreKit`
      `asset` (<=1024B) + `el2/files/t3-secure` fallback for large catalogs, `cryptoFramework.createMd` +
      `updateSync`/`digestSync`, `util.Base64Helper`, `util.TextDecoder.create("utf-8").decodeToString`, and
      `fs.listFileSync` `string[]`.
- [x] **ArkTS strict rules + real EntryAbility wiring**: fixed duplicate `parseThread` and removed all `unknown`
      in `Models.ets`/`Stores.ets`/`Index.ets`, wrapped `@Entry build()` in a container root, and wired real
      `windowSizeChange` (`breakpointStore`) + `colorMode` (`themeStore`) + `t3code://pair` deeplink in `EntryAbility`.

Remaining runtime checks on emulator / device:
1. **Runtime pairing end-to-end** — sign & install HAP on an emulator or device, run `registerPairing({ pairingUrl })`
   against a live `t3` server, verify `webSocket.connect(url, { header })` auth upgrade, catalog persistence, and
   live `ShellSnapshot` rendering.
2. **UI reactivity & wire field check** — confirm `@ObservedV2`/`@Trace` re-renders, `@BuilderParam` slots in
   `WorkspaceShell`, and `Models.ets` parsed projects/threads/timeline items against real server JSON.

---

## Phase 1 — responsive shell + chat timeline  🔶 scaffolded (structure done, UI needs Gate 0)

- [x] `commons/uikit` HAR: `WorkspaceShell` + compact/medium/expanded breakpoints (scaffold). The five
      oklch theme palettes are exported from the bundle but need a conversion layer; the hex `t3-code`
      light/dark theme is live via `Theme.ets`.
- [🔶] Session list / thread timeline / composer / pairing — present in the entry root page as a structural
      scaffold (not yet extracted into a `features/chats` HAR; no HAST Markdown, tool-fold cards, or
      approval UI yet).
- [ ] Wire `BoundedThreadSnapshotLoader` + `ThreadHistoryController` + incremental WS streaming into the
      facade for the 120Hz live timeline (currently `watchThreadSnapshot` polls the bounded snapshot).

## Phase 2–4

Tracked in the README roadmap. Phase 2: native review/diff + Git + file browser + checkpoints. Phase 3:
Ghostty terminal (ArkWeb + WASM) + live preview + T3 Connect. Phase 4: Forge + Share/Live-View/Form kits
+ 2in1 keyboard.
