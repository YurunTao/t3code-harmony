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
DevEco Studio `26.0.1` (`hvigorw 6.26.22` + HarmonyOS SDK API 26 + `es2abc`), and all 18 offline
runtime smoke checks pass (`SMOKE OK`). What has **not yet run** is live runtime execution on a
signed HarmonyOS emulator or device against a live `t3` server.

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

## Gate 0 — Emulator & Live Server Verification Checklist (Next)

1. **Enable debug signing in DevEco Studio**
   - Open `<workspace>/t3code-harmony` in DevEco Studio 26.0.1.
   - Go to **File -> Project Structure -> Project -> Signing Configs**, check **Automatically
     generate signature** (signs in with Huawei ID / local debug cert) so `hvigorw` produces
     `products/entry/build/default/outputs/default/entry-default-signed.hap`.
2. **Start an emulator & run**
   - Launch `Mate 90 Pro` (compact phone), `Mate X8` (foldable), or `MatePad Pro 13` (tablet),
     then click **Run** in DevEco Studio or run `node tools/dev-build.mjs --install`.
3. **Pair against a live `t3` server**
   - On the host PC, start `t3` server listening on LAN / all interfaces and run `t3 pair`.
   - From the HarmonyOS emulator, reach the host PC via your host LAN IP (or `10.0.2.2:<port>` if
     NAT-bridged) using the **Pairing URL** or **Host + Code** tab (or `hdc shell aa start -a
     EntryAbility -b com.t3code.harmony -U "t3code://pair?..."`).
4. **Verify end-to-end flows**
   - Pairing succeeds -> environment persists across cold restart -> phase dot turns `connected`.
   - Projects & threads load -> open thread -> live WS streaming deltas render smoothly -> send a
     message & stop/approve a pending tool request.
   - Open `Tools` inspector -> verify Git status/diff, File browser drill-down & code view,
     PTY Terminal attach + send `ls`, Preview ArkWeb, and Forge PR/Issue/Workflow/Usage tabs.
   - Test compact (`Mate 90 Pro`), foldable (`Mate X8`), and tablet (`MatePad Pro 13`) layouts.
