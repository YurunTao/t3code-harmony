# T3 Code — HarmonyOS

A native **HarmonyOS** client for the [`t3`](https://github.com/t3dotcode/t3) coding-agent server, built
with **Plan A2**: pure ArkUI V2 screens driven by the official `@t3tools/client-runtime` connection graph,
with the platform's high-complexity rich views (terminal, previews) delegated to isolated `ArkWeb`
micro-components later.

The goal is one HAP that runs on **phone, foldable, tablet, and HarmonyOS 2in1 PC**, giving full remote
control of a `t3` server running on a desktop or VPS — no React Native, no browser shell, no rewritten
protocol layer.

> **Status: runtime verified; core builds on SDK API 26; Phase 1–4 feature modules scaffolded & integrated.**
> The client-runtime graph is bundled, adapted to HarmonyOS kits, and proven to build and run offline via a
> Node smoke test; the `T3Runtime` facade (shell / commands / thread snapshots) is verified the same way. The
> core (`t3runtime`, `uikit`, `entry`) compiles in DevEco 26 / SDK API 26 (`hvigorw assembleHap`). The Phase
> 1–4 feature HARs (`chats`, `workspace`, `forge`, `settings`) and the entry integration that composes them are
> built as a **structural scaffold** — they need the on-device build/iteration pass (Gate 0) in
> [`docs/PROGRESS.md`](docs/PROGRESS.md), since this environment has no ArkTS compiler or device. Phase 2–4
> data wiring (git/diff/forge facade APIs) and device features (Share/Live-View/Form kits) are the next layer.

---

## Architecture

```
┌─ products/entry (HAP) ───────────────────────────────────────────────┐
│  EntryAbility (runtime start, window→breakpoint, colorMode→theme,      │
│  deeplink) · pages/Index (composes the feature HARs into WorkspaceShell)│
├─ feature HARs ───────────────────────────────────────────────────────┤
│  chats:     SessionList · ThreadTimeline · Composer · MarkdownView ·    │
│             NewChatSheet · ApprovalCard                                 │
│  workspace: GitPanel · DiffReviewView · FileBrowser · TerminalView ·    │
│             PreviewView · WorkspaceStore                                │
│  forge:     PullRequestList · IssueList · WorkflowView · UsageDashboard │
│  settings:  PairingScreen · EnvironmentList · ThemeSettings             │
├─ commons/uikit (HAR) ────────────────────────────────────────────────┤
│  Breakpoint.ets (compact/medium/expanded) · WorkspaceShell.ets        │
├─ commons/t3runtime (HAR) ────────────────────────────────────────────┤
│  src/main/js/t3runtime.js  ← bundled @t3tools/client-runtime +         │
│                              contracts + shared + effect + noble       │
│  src/main/ets/                                                         │
│    HarmonyNativeHost.ets ← NativeHost on HarmonyOS kits (SDK API 26)   │
│    T3RuntimeClient.ets   ← ArkTS singleton (getRuntime)                │
│    store/{Theme,Models,Stores}.ets ← @ObservedV2 state ← facade        │
│    AppStateManager.ets   ← foreground/background signal source         │
└────────────────────────────────────────────────────────────────────────┘
```

The runtime never rewrites T3's protocol. `tools/bundle-client-runtime.mjs` bundles the real
`@t3tools/client-runtime` (resolved from a sibling `t3code-check` checkout) into a single ESM file. The
ArkTS layer implements a small `NativeHost` contract — WebSocket with handshake headers, HTTP, secure
storage, file cache, crypto, network/app-state signals — and the bundled `Connection.layerWithOptions`
graph runs on top of it through a `ManagedRuntime`. The `T3Runtime` facade exposes shell/command/thread
 APIs as Promises + callbacks; `@ObservedV2` stores in `t3runtime/store` bridge those to ArkUI V2.

### Why this shape works

- **`client-runtime` is UI-agnostic.** Web, desktop, and mobile all share it; it only needs a platform
  host for transport, storage, and signals. That host is ~20 methods, not a protocol reimplementation.
- **`directWebSocketHeaders: true`.** HarmonyOS `webSocket.connect(url, { header })` carries `Authorization`
  / `DPoP` natively, so the client skips the browser-only websocket-ticket round trip.
- **DPoP in pure JS.** The relay signer uses `@noble/curves` P-256, mirroring the server's verification in
  `packages/shared/src/dpop.ts` byte-for-byte — no keystore native module required.

---

## Prerequisites

| Need | Why |
| --- | --- |
| **DevEco Studio 5.0+** (HarmonyOS NEXT SDK, API 12+) | Build/sign/run the HAP |
| **Node.js 18+** | Run the bundler and the smoke test |
| **A sibling `t3code-check` checkout** of `t3` | The bundler resolves `@t3tools/*` from `../t3code-check/packages/*` via junctions |
| **A running `t3` server** (desktop or VPS) | Pair against it from the debug page |

The bundler expects `t3code-check` to sit next to this repo:

```
<workspace>/
  ├─ t3code-check\      ← the t3 monorepo (source of @t3tools/*)
  └─ t3code-harmony\    ← this repo
```

If your layout differs, set the path in `tools/bundle-client-runtime.mjs` (`repoRoot`/junction targets).

---

## Build

```powershell
# 1. Install bundler deps (once). Uses a workspace-local npm cache to stay sandbox-friendly.
$env:npm_config_cache = "$PWD\.npm-cache-t3harmony"
cd tools; npm install --ignore-scripts; cd ..

# 2. Link the @t3tools/* packages from the sibling checkout (once).
#    Junctions live in tools/node_modules/@t3tools/* → ../t3code-check/packages/*

# 3. Bundle the client runtime → commons/t3runtime/src/main/js/t3runtime.js
node tools/bundle-client-runtime.mjs        # add --minify for a production bundle

# 4. (Optional) Generate placeholder icons — already committed, re-run only if missing.
node tools/generate-icons.mjs

# 5. Prove the graph builds offline (no device, no server):
node tools/smoke/bundle-smoke.mjs
```

Then open the repo root in **DevEco Studio**, let it sync the hvigor project, add a signing config
(*File → Project Structure → Signing Configs*), and run the `entry` module on an emulator or device.

> **Note on esbuild in sandboxes:** esbuild spawns a native service process. In a restricted sandbox that
> spawn can be denied (`EPERM`); run the bundler with permission to spawn child processes. On a normal
> dev machine this is a non-issue.

---

## Phase 0 debug page

`products/entry/src/main/ets/pages/Index.ets` is the smallest surface that exercises the whole stack:

1. `EntryAbility.onCreate` starts `T3RuntimeClient` against the ability's `cacheDir`.
2. The page calls `registerPairing({ pairingUrl })` — the runtime fetches the environment descriptor over
   HTTP, pairs, and persists the catalog to AssetStore.
3. `listEnvironments()` reads the catalog back and renders it.

This validates the native host, the bundled connection graph, secure-storage persistence, and the ArkUI
layer together on device.

---

## Roadmap

| Phase | Scope | Status |
| --- | --- | --- |
| **0** | Bundle pipeline, native-host adapters, runtime facade, Stage skeleton, debug page, offline smoke test | ✅ Done (on-device Gate 0 pending) |
| **1** | One-design responsive shell, session list, `NewChat`, 120Hz native Markdown chat timeline, composer, approval cards | ⬜ Next |
| **2** | Native code review (Diff), Git workflow, file browser, Checkpoint rollback | ⬜ |
| **3** | Ghostty terminal (ArkWeb + WASM), live preview, T3 Connect cloud account | ⬜ |
| **4** | Forge (PR/Issues/Workflows/Usage), Share Kit, Live View / Form Kit, 2in1 keyboard | ⬜ |

See [`docs/PROGRESS.md`](docs/PROGRESS.md) for the detailed, per-task log.

---

## Key files

| Path | Role |
| --- | --- |
| `tools/bundle-client-runtime.mjs` | Bundles `@t3tools/client-runtime` → `t3runtime.js` |
| `runtime/src/entry.ts` | Bundle entry: re-exports the facade + native-host contract |
| `runtime/src/nativeHost.ts` | The `NativeHost` contract (the only platform surface) |
| `runtime/src/ohos*.ts` | The six adapters (websocket/http/crypto/storage/cache/platform) + relay |
| `runtime/src/ohosHostLayer.ts` | Assembles the layers under `Connection.layerWithOptions` |
| `runtime/src/runtime.ts` | `T3Runtime` facade over a `ManagedRuntime` |
| `commons/t3runtime/src/main/ets/HarmonyNativeHost.ets` | `NativeHost` implemented on HarmonyOS kits |
| `commons/t3runtime/src/main/ets/T3RuntimeClient.ets` | ArkTS singleton facade |
| `products/entry/src/main/ets/entryability/EntryAbility.ets` | App entry, runtime lifecycle |
| `products/entry/src/main/ets/pages/Index.ets` | Phase 0 debug page |

---

## License

MIT. The bundled `@t3tools/*` code retains its upstream license; see the `t3` repository.
