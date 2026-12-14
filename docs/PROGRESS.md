# Progress Log

Detailed, per-task record of the HarmonyOS port (Plan A2: Native ArkUI V2 + bundled upstream
`@t3tools/client-runtime` JS kernel). This file tracks what is compile-verified, what is
smoke-verified, and what remains for **emulator / device runtime verification (Gate 0)**.

---

## Current status

| Layer | State | Verified? |
| --- | --- | --- |
| Bundle pipeline (`tools/`, `runtime/src`) | **Done** — `t3runtime.js` (4.0 MB, ES2021) | ✅ Node smoke (21/21) |
| Native host contract + 6 adapters + DPoP relay + Clerk OAuth | **Done** — iterable HTTP headers, `Set-Cookie`, deferred WS `connect()`, `RpcPermissionGuard`, `ohosClerk`, `ohosThemes`, `openExternalUrl`, `copyToClipboard` | ✅ Smoke + `hvigorw` + Emulator |
| `T3Runtime` facade v4 (55+ methods + T3 Connect Cloud) | **Done** — Pairing, T3 Connect (Google/GitHub/Email OAuth, Cloud Environments, Host Requests), Shell, Live Thread WS stream (`thinking` + grouped `tool_group` + Proposed Plans + `user_input` questions), Model/Effort/RuntimeMode/PlanMode, `getThreadDiff`, Git/Files/PTY/Previews, Forge | ✅ Smoke (21/21) |
| `commons/t3runtime` HAR (`HarmonyNativeHost`, `Stores`, `Models`, `Theme`, `ohosUrlShim`) | **Done** — SDK API 26, `CloudStore`, 6 Official OKLCH themes + Text Size + Project Monograms, `UIAbilityContext` system browser & pasteboard bridge | ✅ `hvigorw assembleHap` + Emulator |
| `commons/uikit` HAR (`Breakpoints`, `WorkspaceShell`) | **Done** — compact phone (`<600vp`) + foldable 2-pane (`600–840vp`, 288vp rail) + tablet/2in1 3-pane (`>=840vp`, 328vp rail + content + 356vp inspector), theme-matched dividers | ✅ Live Phone + Foldable + 13" Tablet |
| `features/chats` HAR (`SessionList`, `ThreadTimeline`, `MarkdownView`, `Composer`, `ApprovalCard`, `ModelPickerSheet`, `NewChatSheet`) | **Done** — official UI parity: Project Folders + monograms, Active/All/Settled/Archived filters, collapsible Thought & Tool Groups, inline Markdown + code Copy + tables, Proposed Plan approval, User Input cards, floating Composer + Model & Permissions sheet | ✅ Live Phone + Foldable + Tablet |
| `features/workspace` HAR (`WorkspaceStore`, `GitPanel`, `DiffReviewView`, `FileBrowser`, `TerminalView`, `PreviewView`) | **Done** — `getThreadDiff` file switcher + inline `"Comment to Agent"`, Git/Files/PTY/Preview RPCs + keyboard bar + ArkWeb | ✅ `hvigorw assembleHap` + Emulator |
| `features/forge` HAR (`ForgeStore`, `PullRequestList`, `IssueList`, `WorkflowView`, `UsageDashboard`) | **Done** — wired to real `listPullRequests`, `listIssues`, `watchWorkflows`, `getServerOverview` (centered 880vp wide layout) | ✅ `hvigorw assembleHap` + Emulator |
| `features/settings` HAR (`WelcomeScreen`, `T3ConnectScreen`, `PairingScreen`, `EnvironmentList`, `ThemeSettings`) | **Done** — pure-black Welcome hero, T3 Connect (Google/GitHub/Email OTP + Cloud Machines + Host Requests), `@kit.ScanKit` QR scan, 6 official OKLCH themes + Text Size | ✅ Live Phone + Foldable + Tablet |
| `products/entry` HAP (`EntryAbility`, `pages/Index.ets`) | **Done** — integrates all 6 HARs, `.onAreaChange` + `windowSizeChange` responsive breakpoints, `com.t3tools.t3code://callback` OAuth deep links, bottom tab bar (phone) / top nav chips (foldable & tablet) | ✅ `hvigorw assembleHap` (0 errors, 9.12 MB) |
| Dev build helper (`tools/dev-build.mjs`) | **Done** — one-command bundle + smoke + `hvigorw` + optional `hdc install` | ✅ Tested |

**The honest boundary:** All 7 HarmonyOS modules (`t3runtime`, `uikit`, `chats`, `workspace`, `forge`,
`settings`, `entry`) and the ES2021 `t3runtime.js` bundle compile cleanly with **0 errors** through
DevEco Studio `26.0.1` (`hvigorw 6.26.22` + HarmonyOS SDK API 26 + `es2abc`), pass all **21/21**
offline runtime smoke checks (`SMOKE OK`), and have been **live-verified across all 3 responsive
device classes** (`entry-default-signed.hap`, 9.12 MB, 0 crashes):
- **Phone (`Mate 90 Pro`, compact `<600vp`)**: Live `local-t3-server` server pairing, grouped Project Folders, live streaming Thread timeline with collapsible Thought & Tool Groups, Model & Permissions picker, and live **T3 Connect Google OAuth** (`clerk.t3.codes` accepted `com.t3tools.t3code://callback` and launched Huawei System Browser to `accounts.google.com` without GMS).
- **Foldable (`Mate X8` unfolded, `2340×2424`, `749vp`, medium 2-pane)**: Verified 2-pane split layout, centered `680vp` overlays, top nav chips, and zero-clipping sidebar filter pills.
- **Tablet (`2880×1920`, `1440vp`, expanded 3-pane)**: Verified 3-pane layout (`328vp` sidebar + center pane + `356vp` `Git/Diff/Files/Term/Web` inspector), centered `680vp` Settings/Connect overlays, and live Light ↔ Dark (`Iris`) OKLCH theme switching.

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

## Gate 0 — Emulator & Live Server Verification ✅ PASSED

Verified end-to-end on `Mate 90 Pro` emulator (`emulator 7.0.0.130`, `x86_64`, `127.0.0.1:5555`) against
live T3 Code server `local-t3-server` (`http://192.168.x.x:3773`):
- [x] **Automatic debug signing + signed HAP**: `entry-default-signed.hap` (8.45 MB) installs and
      launches cleanly (`com.t3code.harmony` / `EntryAbility`), `.sign/` added to `.gitignore`.
- [x] **ArkJS runtime & protocol fixes caught and verified live**:
      1. `runtime/src/earlyPolyfills.js` injected at line 1 via esbuild `banner.js` so
         `TextEncoder`/`TextDecoder`/`AbortController`/`Blob`/`File`/`DOMException`/`btoa`/`atob`
         and hardware-CSPRNG-backed `globalThis.crypto` exist before top-level `effect` and
         `@noble/hashes` evaluation.
      2. `tools/bundle-client-runtime.mjs` chunks `WsRpcGroup = RpcGroup.make(275 args)` into
         five `<= 64`-arg `.add(...)` calls for ArkCompiler compatibility.
      3. `runtime/src/ohosHttp.ts` handles `URL` instances (`.href`) in `ohosFetch` and exposes
         iterable `Headers` + `getSetCookie()`.
      4. `runtime/src/ohosRelay.ts` extracts 64-byte compact ES256 raw bytes (`toCompactRawBytes()`)
         with `lowS: true` for `@noble/curves@1.9.1`, passing server `/oauth/token` DPoP verification.
      5. `runtime/src/runtime.ts` provides a persistent closeable `Scope.Scope` per environment for
         `makeEnvironmentShellState()`, enabling live `subscribeShell` updates.
      6. `commons/t3runtime/src/main/ets/store/Stores.ets` + `Index.ets` auto-bind the persisted
         environment on cold restart (`Threads (16)` loads automatically on launch).
- [x] **Live E2E flows verified on `Mate 90 Pro`**:
      - `GET /.well-known/t3/environment` (`200 OK`) -> `POST /oauth/token` DPoP pairing ->
        native `webSocket.connect` (`101 Switching Protocols` with direct auth headers).
      - Cold restart persists credentials via AssetStore/el2 and auto-reconnects to `local-t3-server`.
      - Real `Threads (16)` session list, live running thread timeline (`● Agent working…` + `Stop`),
        10 live server providers in `New Chat`, `Tools` inspector, `Forge & Usage`, and Light ↔ Dark
        reactive themes all verified via live screenshots with 0 crashes.

### Phase 4+ — T3 Connect Cloud OAuth, Official UI Parity & Multi-Device Verification ✅
- **T3 Connect & Clerk OAuth (`runtime/src/ohosClerk.ts`, `features/settings/src/main/ets/T3ConnectScreen.ets`)**:
  - Native Clerk Frontend API client (`https://clerk.t3.codes`, `pk_live_Y2xlcmsudDMuY29kZXMk`, JWT template `t3-relay`) with persistent `__client` token in secure storage.
  - Supports **Google OAuth (`oauth_google`)**, **GitHub OAuth (`oauth_github`)**, and **Email 6-digit OTP / Password**, plus cloud server discovery (`listCloudEnvironments` / `connectCloudEnvironment` / `deregisterCloudEnvironment`) and `HostRequest` approvals.
  - Live-tested against production `clerk.t3.codes`: `com.t3tools.t3code://callback` is accepted and returns a real `accounts.google.com` OAuth URL; `HarmonyNativeHost.openExternalUrl` opens Huawei System Browser (`com.huawei.hmos.browser`) with zero GMS dependency; `EntryAbility` captures the callback deep link (`com.t3tools.t3code://callback`) to finish Clerk session exchange.
- **Official 6-Theme OKLCH Engine (`runtime/src/ohosThemes.ts`, `commons/t3runtime/src/main/ets/store/Theme.ets`)**:
  - Uses `@t3tools/shared/mobileTheme` to render all 6 official themes (`t3-code`, `t3-chat`, `grove`, `ocean`, `ember`, `iris`) in Light & Dark modes + 3 text sizes (`Compact / Default / Large`) + deterministic 18-hue project monograms.
- **Official Chat & Workspace UI Parity**:
  - Pure-black `WelcomeScreen` hero, grouped Project Folders + `Active / All / Settled / Archived` filters, collapsible `✦ Thought` and `$ Used N tools` activity groups, Proposed Plan approval card, rich `user_input` question cards, inline Markdown + code Copy + tables, floating rounded `Composer` with live `Model & Permissions` picker (`low / medium / high`, `Supervised / Auto edits / Auto / Full access`, `Build / Plan`), `getThreadDiff` file switcher + inline `"Comment to Agent"`.
- **Multi-Device Verification (All 3 Breakpoints Live-Verified, 0 Crashes)**:
  - Fixed tablet/foldable cold-launch breakpoint race by attaching `.onAreaChange` (exact `vp` width) to the root container in `Index.ets` + post-`loadContent` sync in `EntryAbility.ets`, widening sidebars (`328vp` tablet / `288vp` foldable) so all 4 filter pills fit unclipped, and centering overlays at `maxWidth: 680vp`.
  - Verified live on `Mate 90 Pro` (`compact`, phone), `Mate X8` unfolded (`2340×2424`, `749vp`, `medium` 2-pane), and `13" Tablet` (`2880×1920`, `1440vp`, `expanded` 3-pane Light + `Iris` Dark).

### Phase 5 — Full 21-Page Official Settings Hub & Live Client/Server Sync ✅
- **Runtime Facade v5 (26/26 Node smoke checks PASS)**:
  - Added client preferences persistence (`loadClientPreferencesJson` / `saveClientPreferencesJson`), sandbox cache metrics & clear (`getCacheSizeBytes` / `clearCacheFiles`), structured `getDiagnosticsReport()`, live `server.getConfig` + `server.updateSettings` (`getServerSettings` / `updateServerSettings`), `serverRefreshProviders`, `startProviderAuth` / `logoutProviderAuth`, `projectsMutate` (`createProject` / `updateProject` / `deleteProject`), live `scheduledTasksSubscribe` + `createScheduledTask` / `setScheduledTaskEnabled` / `runScheduledTaskNow` / `deleteScheduledTask`, and `orchestration.getArchivedShellSnapshot` (`listArchivedThreads`).
- **Reactive Stores (`Preferences.ets`, `ServerSettingsStore.ets`, upgraded `Theme.ets`)**:
  - `preferencesStore` persists every official client setting across restarts (verified via `aa force-stop` + relaunch on 13" Tablet) and supports independent Light & Dark theme IDs plus custom Text (`12–20pt`), Code (`10–18pt`), and Terminal (`8–20pt`) font sizes.
- **21-Page Searchable Master-Detail Settings Hub (`SettingsHub.ets`, `ClientPreferencePages.ets`, `ServerSettingsPages.ets`, `ThemeSettings.ets`)**:
  - Live Chinese + English keyword search across all 5 official groups (`Connections`, `Preferences`, `Agents`, `Code`, `System`) in a tablet 2-pane Master-Detail split and phone push-navigation layout.
  - All preferences wired live across `ThreadTimeline` (`toolCallVisibility`, `chatWidth`), `Composer` (`effortDisplay`, `composerEnterBehavior`), `SessionList` (`threadRowCompact`, `threadRowUniformHeight`, row metadata badges), `DiffReviewView` (`diffColorScheme`, `codeFontSize`, `codeWordBreak`), `TerminalView` (`terminalFontSize`), `UsageDashboard` (`usageLimitsShowUsed`), and `Index` (`navigationTabOrder`, `hiddenNavigationTabs`, `useLastProjectForNewThreads`).
  - Built signed HAP (`10.52 MB`, 0 errors) and live-verified on 13" MatePad Pro (`2880×1920`, 0 crashes).

Next optional enhancements:
- Native voice dictation (Core Speech Kit), HarmonyOS Push Kit remote notifications, and native GPU terminal renderer (libghostty N-API).
