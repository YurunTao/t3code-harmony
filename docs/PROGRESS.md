# Progress Log

Detailed, per-task record of the HarmonyOS port (Plan A2: Native ArkUI V2 + bundled upstream
`@t3tools/client-runtime` JS kernel). This file tracks what is compile-verified, what is
smoke-verified, and what remains for **emulator / device runtime verification (Gate 0)**.

---

## Current status

| Layer | State | Verified? |
| --- | --- | --- |
| Bundle pipeline (`tools/`, `runtime/src`) | **Done** — `t3runtime.js` (3.5 MB, ES2021) | ✅ Node smoke (18/18) |
| Native host contract + 6 adapters + DPoP relay | **Done** — iterable HTTP headers, `Set-Cookie`, deferred WS `connect()`, `RpcPermissionGuard` | ✅ Smoke + `hvigorw` |
| `T3Runtime` facade v3 (Phase 1–4 RPCs + live WS streaming) | **Done** — 35 methods covering Pairing, Shell, Live Thread WS stream, Approvals, Git/Diff/Files, Terminal PTY, Previews, Forge PRs/Issues/Workflows/Usage | ✅ Smoke (18/18) |
| `commons/t3runtime` HAR (`HarmonyNativeHost`, `Stores`, `Models`, `Theme`, `ohosUrlShim`) | **Done** — SDK API 26, live `watchThread`, `ServerOverview`, `URL.parseURL` shim | ✅ `hvigorw assembleHap` |
| `commons/uikit` HAR (`Breakpoints`, `WorkspaceShell`) | **Done** — compact phone root/push/overlay + foldable 2-pane + tablet/2in1 3-pane | ✅ `hvigorw assembleHap` |
| `features/chats` HAR (`SessionList`, `ThreadTimeline`, `MarkdownView`, `Composer`, `ApprovalCard`, `NewChatSheet`) | **Done** — live phase dots, search, native 120Hz Markdown blocks, real approval dispatch, provider picker | ✅ `hvigorw assembleHap` |
| `features/workspace` HAR (`WorkspaceStore`, `GitPanel`, `DiffReviewView`, `FileBrowser`, `TerminalView`, `PreviewView`) | **Done** — wired to real Facade v3 Git/Diff/Files/PTY/Preview RPCs + keyboard bar + ArkWeb | ✅ `hvigorw assembleHap` |
| `features/forge` HAR (`ForgeStore`, `PullRequestList`, `IssueList`, `WorkflowView`, `UsageDashboard`) | **Done** — wired to real `listPullRequests`, `listIssues`, `watchWorkflows`, `getServerOverview` | ✅ `hvigorw assembleHap` |
| `features/settings` HAR (`PairingScreen`, `EnvironmentList`, `ThemeSettings`) | **Done** — `@kit.ScanKit` QR scan (with `canIUse` SysCap guard), URL & Host+Code tabs, theme switcher | ✅ `hvigorw assembleHap` |
| `products/entry` HAP (`EntryAbility`, `pages/Index.ets`) | **Done** — integrates all 6 HARs, `windowSizeChange`, `colorMode`, `t3code://pair` deeplink | ✅ `hvigorw assembleHap` (0 errors) |
| Dev build helper (`tools/dev-build.mjs`) | **Done** — one-command bundle + smoke + `hvigorw` + optional `hdc install` | ✅ Tested |

**The honest boundary:** All 7 HarmonyOS modules (`t3runtime`, `uikit`, `chats`, `workspace`, `forge`,
`settings`, `entry`) and the ES2021 `t3runtime.js` bundle compile cleanly with **0 errors** through
DevEco Studio `26.0.1` (`hvigorw 6.26.22` + HarmonyOS SDK API 26 + `es2abc`), pass all 18 offline
runtime smoke checks (`SMOKE OK`), and have now **booted and rendered cleanly on the `Mate 90 Pro`
HarmonyOS emulator** (`entry-default-signed.hap`, 8.43 MB, 0 crashes, Light/Dark reactive theme,
Settings, Pairing, and Forge screens verified via live screenshots and `-uiLayout`). What remains is
end-to-end live pairing & chat/workspace verification against a running `t3` server.

---

## Completed Milestones

### Phase 0 — Bundle pipeline, native host, skeleton ✅
- `tools/bundle-client-runtime.mjs` bundles `runtime/src/entry.ts` (target `es2021`, non-browser export
  conditions) into `commons/t3runtime/src/main/js/t3runtime.js`.
- `runtime/src/ohosHostLayer.ts` wires `ohosWebSocketLayer`, `ohosHttpLayer`, `ohosCryptoLayer`,
  `ohosStorageLayer`, `ohosCacheLayer`, `ohosPlatformLayer`, `ohosRelayLayer`,
  `BoundedThreadSnapshotLoader.layer`, and `RpcPermissionGuard` under
  `Connection.layerWithOptions({ directWebSocketHeaders: true })`.
- Fixed key runtime bridge pitfalls ahead of emulator testing:
  - `ohosHttp.ts`: implemented full iterable `Headers` interface (`[Symbol.iterator]`, `entries`,
    `forEach`, `getSetCookie`) so Effect `FetchHttpClient` preserves `Content-Type`, `Set-Cookie`,
    and `DPoP-Nonce` headers.
  - `HarmonyNativeHost.ets`: preserved array response headers as distinct `[key, value]` tuples;
    deferred `webSocket.connect()` to microtask after listener attachment and propagated `connect()`
    rejections to error/close callbacks.
  - `ohosUrlShim.js`: upgraded to API 9+ `ohosUrl.URL.parseURL` with `.searchParams` alias and
    `URL.parse`.

### Phase 1 — Responsive Shell & Native Chat Timeline ✅
- `WorkspaceShell` supports compact (phone root -> push chat -> overlay inspector), medium
  (foldable 2-pane), and expanded (tablet / 2in1 3-pane) layouts without clipping.
- `ThreadStore` subscribes incrementally via `ORCHESTRATION_V2_WS_METHODS.subscribeThread` +
  `applyThreadStreamItem` (32ms throttled delta emit) with bounded snapshot hydration.
- `MarkdownView` renders headings, fenced code blocks (scrollable + selectable), blockquotes,
  bullet lists, GFM task checkboxes, and paragraphs natively in ArkUI.
- `ApprovalCard` binds real `PendingRuntimeRequestView` (`requestId`) to `respondToApproval`.
- `NewChatSheet` populates projects and server-advertised providers from `getServerOverview`.

### Phase 2–3 — Workspace (Git, Diff, Files, PTY Terminal, Preview) ✅
- Pure-TS projectors (`runtime/src/projectors.ts`) map upstream contract responses for Git status,
  commits, LCS line diffs (`buildLineDiff`), remote directory listing & file reading, PTY output
  streaming (`terminalAttach` / `terminalWrite` / `terminalResize` / `terminalClose`), and
  `previewList`.
- `TerminalView` combines live PTY console output, ArkUI keyboard accessory keys (`Esc`, `Tab`,
  `Ctrl+C`, `↑`, `↓`), command entry, and optional `ArkWeb` rendering.
- `PreviewView` renders active preview sessions or manual URLs inside `ArkWeb`.

### Phase 4 — Forge, Settings & Entry Integration ✅
- `ForgeStore` & views (`PullRequestList`, `IssueList`, `WorkflowView`, `UsageDashboard`) wired to
  `listPullRequests`, `listIssues`, `watchWorkflows`, and `getServerOverview`.
- `PairingScreen` supports `t3 pair` URL paste, manual `Host + Code`, and `@kit.ScanKit` QR
  scanning guarded by `canIUse("SystemCapability.Multimedia.Scan.ScanBarcode")`.
- `products/entry/src/main/ets/pages/Index.ets` integrates all 6 HARs with clean navigation,
  inspector tabs, Forge/Settings/Pair/NewChat overlays, and `EntryAbility` lifecycle hooks.

---

## Gate 0 — Emulator Verification Progress

Verified live on `Mate 90 Pro` emulator (`emulator 7.0.0.130`, `x86_64`, `127.0.0.1:5555`):
- [x] **Automatic debug signing + signed HAP**: `entry-default-signed.hap` (8.43 MB) installs and
      launches cleanly (`com.t3code.harmony` / `EntryAbility`), `.sign/` added to `.gitignore`.
- [x] **ArkJS runtime startup fixes caught on emulator**:
      1. `runtime/src/earlyPolyfills.js` injected at line 1 via esbuild `banner.js` so
         `TextEncoder`/`TextDecoder`/`AbortController`/`Blob`/`File`/`DOMException`/`btoa`/`atob`
         exist before `effect`'s top-level `new TextEncoder()` initializers run.
      2. `tools/bundle-client-runtime.mjs` chunks `WsRpcGroup = RpcGroup.make(275 args)` into
         five `<= 64`-arg `.add(...)` calls to work around ArkCompiler's >255-argument call/rest-arg
         miscompilation (`rpc.middleware` undefined).
      3. `ohosUrlShim.js` & `globals.ts` add ES2024 `URL.canParse`.
      4. `dev-build.mjs --rebuild-bundle` runs `hvigorw clean assembleHap` so HAR `.js` updates are
         never skipped by hvigor's incremental cache.
- [x] **Live UI verified on `Mate 90 Pro`**: Home Pairing screen, Settings (Pairing / Environments /
      Appearance), live Light ↔ Dark `@ObservedV2` theme switch, and Forge & Usage screens all
      render with 0 crashes; fixed `⚙` button padding, dark-mode input `placeholderColor`, and
      Settings `Scroll` top alignment from screenshot review.

Remaining live-server E2E checks:
1. **Pair against live `t3` server** — run `t3 pair` on the host PC (already listening on
   `0.0.0.0:3773`, reachable from the emulator via `http://10.0.2.2:3773` or `http://192.168.x.x:3773`)
   and pair via the **Pairing URL** or **Host + Code** tab (or `t3code://pair?...` deeplink).
2. **Verify end-to-end flows** — environment persistence across cold restart, live WS streaming
   deltas, send/stop/approval actions, `Tools` inspector (Git / Diff / Files / PTY Terminal /
   Preview), Forge data tabs, and multi-form-factor layouts (`Mate X8` foldable, `MatePad Pro 13`
   tablet).
