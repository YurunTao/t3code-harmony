# Progress Log

Detailed, per-task record of the HarmonyOS port. The README covers the overview; this file tracks what is
done, what is pending, and — critically — the assumptions that **must be confirmed on a device (Gate 0)**
because they could not be validated offline.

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

## Gate 0 — assumptions to confirm on a device

These were written from HarmonyOS kit knowledge but **could not be compiled or run offline**. Each is
isolated to one method, so a fix is local. Verify in this order:

1. **JS↔ArkTS interop for the bundle.** Whether `src/main/js/t3runtime.js` (a 2.9 MB self-contained ESM
   bundle) imports cleanly from `.ets` via the adjacent `.d.ts`, and whether the stray
   `src/main/js/package.json` (`{"type":"module"}`, present only so the Node smoke test treats the bundle
   as ESM) is inert to hvigor/ohpm. *If ohpm objects, delete that package.json — the HarmonyOS build does
   not need it; only `tools/smoke` does.*
2. **`HarmonyNativeHost.request`** — `@ohos.net.http` response shape (`responseCode`, `result`, `headers`).
   Phase 0 uses the stable http API; the plan's `rcp` (streaming/cancellation) is a later upgrade.
3. **`openWebSocket`** — `webSocket.connect(url, { header })` carrying auth/DPoP headers, and the
   `on('open'|'message'|'close'|'error')` event shapes.
4. **AssetStore** — `assetStore.get/put/delete` promise shapes, and whether the catalog exceeds the
   per-item size limit (if so, move to the planned AssetStore-master-key + AES-GCM-file scheme).
5. **`connection.getNetCapabilities()`** — bearer-type mapping (Wi-Fi vs cellular) for the reconnect probe.
   Phase 0 polls every 3s; event-driven watching is a later optimization.
6. **`cryptoFramework`** — `generateRandomSync` and `createMessageDigest('SHA256')` output shapes.
7. **`systemDateTime.getUptimeSync(STARTUP)`** — units (assumed nanoseconds).
8. **Pairing end-to-end** — `registerPairing({ pairingUrl })` against a real `t3` server: descriptor fetch,
   token exchange, catalog persistence, and a live session list.

---

## Phase 1 — responsive shell + chat timeline  ⬜ next

- [ ] `commons/uikit` HAR: the five theme palettes (light/dark), `WorkspaceShell`, compact/medium/expanded
      breakpoints (`<600vp` single column, `600–840vp` split, `≥840vp` three-column + keyboard shortcuts).
- [ ] `features/chats`: session list (grouped by environment/project, status dots, unread, pin, search),
      `NewChat` (provider/model/worktree pickers), the thread timeline (`List` + `Repeat` virtualization,
      native HAST Markdown, tool-call fold cards, subagent progress, proposed-plan approval, permission
      banners, `request_secret` input), and the composer (`@`/`/` triggers, attachment picker, stop/queue).
- [ ] Wire `BoundedThreadSnapshotLoader` + `ThreadHistoryController` into `ohosHostLayer.ts` (deferred from
      Phase 0, which only needed `ShellSnapshotLoader`).

## Phase 2–4

Tracked in the README roadmap. Phase 2: native review/diff + Git + file browser + checkpoints. Phase 3:
Ghostty terminal (ArkWeb + WASM) + live preview + T3 Connect. Phase 4: Forge + Share/Live-View/Form kits
+ 2in1 keyboard.
