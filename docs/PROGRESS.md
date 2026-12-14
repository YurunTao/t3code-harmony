# Progress Log

Detailed, per-task record of the HarmonyOS port (Plan A2: Native ArkUI V2 + bundled upstream
`@t3tools/client-runtime` JS kernel). This file tracks what is compile-verified, what is
smoke-verified, and what remains for **emulator / device runtime verification (Gate 0)**.

---

## Current status

| Layer | State | Verified? |
| --- | --- | --- |
| Bundle pipeline (`tools/`, `runtime/src`) | **Done** — `t3runtime.js` (1.69 MB / 1,733.2 KB minified, ES2021, zero `.map`) | ✅ Node smoke (30/30) |
| Native host contract + 6 adapters + DPoP relay + Clerk OAuth | **Done** — event-driven `connection.createNetConnection()` (0 polling), async `@kit.CoreFileKit` I/O + per-path write queue, cached `cryptoFramework.Random`, iterable HTTP headers, `Set-Cookie`, deferred WS `connect()`, `RpcPermissionGuard`, `ohosClerk`, `ohosThemes`, `openExternalUrl`, `copyToClipboard` | ✅ Smoke + `hvigorw` + Emulator |
| `T3Runtime` facade v5 (70+ methods + zero-copy `watchShellView` + background freeze) | **Done** — Pairing, T3 Connect, zero-copy `watchShellView`, adaptive zero-idle-poll `watchEnvironments`, 64ms throttled + background-frozen `watchThread`/`watchWorkflows`/`watchScheduledTasks`, full Client Prefs & Server Settings RPCs | ✅ Smoke (28/28) |
| `commons/t3runtime` HAR (`HarmonyNativeHost`, `Stores`, `ServerSettingsStore`, `Preferences`, `Models`, `Theme`, `ohosUrlShim`) | **Done** — SDK API 26, passive `ServerSettingsStore` + on-demand `ensureScheduledTasksWatch()`, `PreferencesStore`, `CloudStore`, 6 Official OKLCH themes + Text Size + Project Monograms | ✅ `hvigorw assembleHap` + Emulator |
| `commons/uikit` HAR (`Breakpoints`, `WorkspaceShell`) | **Done** — compact phone (`<600vp`) + foldable 2-pane (`600–840vp`, 288vp rail) + tablet/2in1 3-pane (`>=840vp`, 328vp rail + content + 356vp inspector), theme-matched dividers | ✅ Live Phone + Foldable + 13" Tablet |
| `features/chats` HAR (`SessionList`, `ThreadTimeline`, `MarkdownView`, `Composer`, `ApprovalCard`, `ModelPickerSheet`, `NewChatSheet`) | **Done** — LRU-cached `MarkdownView` (128 blocks / 256 spans), virtualized `LazyForEach` `ThreadTimeline` with tail-diff updates, `@Computed`-memoized `SessionList`, official UI parity | ✅ Live Phone + Foldable + Tablet |
| `features/workspace` HAR (`WorkspaceStore`, `GitPanel`, `DiffReviewView`, `FileBrowser`, `TerminalView`, `PreviewView`) | **Done** — lazy per-tab RPCs (`refreshTab`), passive `bind()` while inspector hidden, `getThreadDiff` file switcher + `"Comment to Agent"`, Git/Files/PTY/Preview | ✅ `hvigorw assembleHap` + Emulator |
| `features/forge` HAR (`ForgeStore`, `PullRequestList`, `IssueList`, `WorkflowView`, `UsageDashboard`) | **Done** — passive `setTarget()`, per-tab `activate()` / `deactivate()` (WS workflows stream only open on Workflows sub-tab) | ✅ `hvigorw assembleHap` + Emulator |
| `features/settings` HAR (`SettingsHub`, `ClientPreferencePages`, `ServerSettingsPages`, `SettingsControls`, `WelcomeScreen`, `T3ConnectScreen`, `PairingScreen`, `EnvironmentList`, `ThemeSettings`) | **Done** — 21-page searchable Master-Detail Settings Hub with `@Computed filteredGroups`, on-demand `watchScheduledTasks` + async storage/diagnostics | ✅ Live Phone + Foldable + Tablet |
| `products/entry` HAP (`EntryAbility`, `pages/Index.ets`) | **Done** — integrates all 6 HARs, edge-to-edge immersion, `ImageLightbox`, `AppStateManager` background suspension, lazy tab/inspector activation, `.onAreaChange` + `windowSizeChange` breakpoints | ✅ `hvigorw assembleHap -p buildMode=release` (0 errors, 5.84 MB) |
| Dev build helper (`tools/dev-build.mjs`) | **Done** — one-command minified bundle + smoke + `hvigorw` (`--release` / debug) + optional `hdc install` | ✅ Tested |

**The honest boundary:** All 7 HarmonyOS modules (`t3runtime`, `uikit`, `chats`, `workspace`, `forge`,
`settings`, `entry`) and the minified ES2021 `t3runtime.js` bundle (1,727.7 KB) compile cleanly with **0 errors** through
DevEco Studio `26.0.1` (`hvigorw 6.26.22` + HarmonyOS SDK API 26 + `es2abc`), pass all **28/28**
offline runtime smoke checks (`SMOKE OK`), and have been **live-verified across all 3 responsive
device classes** (Release signed HAP `5.71 MB`, `modules.abc` `5.62 MB`, idle/background CPU `0.0%`, 0 crashes):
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

### Phase 5 — Full 21-Page Official Settings Hub ✅
- Searchable 5-group Master-Detail `SettingsHub` covering all 21 official pages (Connections,
  Preferences, Agents, Code, System), persistent `PreferencesStore`, and live `ServerSettingsStore`.

### Phase 6 — Performance & Power Optimization ✅
- **Zero idle polling & background freeze**:
  - Replaced `HarmonyNativeHost` 3s `setInterval` network poller with event-driven
    `connection.createNetConnection()` (`netAvailable`/`netCapabilitiesChange`/`netLost`/`netUnavailable`).
  - Replaced `T3Runtime.watchEnvironments` 1.5s `setInterval` with fingerprint deduplication +
    foreground-only adaptive backoff timer (0 timers once settled or backgrounded).
  - Suspended UI projections & ArkUI emissions in `watchShellView`, `watchThread` (64ms throttle),
    `watchWorkflows`, and `watchScheduledTasks` while `AppStateManager.current() === "background"`,
    flushing a single latest view on foreground resume.
  - Added `AppStateManager.subscribe` in `Index.ets` to deactivate Forge workflows, scheduled tasks
    watch, and PTY terminal stream on background.
- **Lazy stores & zero-copy shell**:
  - Added `projectShellView` / `watchShellView` to eliminate `JSON.stringify` -> `JSON.parse` on
    every shell tick.
  - Made `ForgeStore`, `ServerSettingsStore`, and `WorkspaceStore` passive on startup; each tab
    fetches only its own RPC/stream on demand (`activate()`, `ensureScheduledTasksWatch()`, `refreshTab()`).
- **120Hz ArkUI rendering & async I/O**:
  - Bounded LRU caches in `MarkdownView` (`128` block parses, `256` inline span parses) + timer cleanup.
  - Virtualized `ThreadTimeline` with `LazyForEach` + `TimelineDataSource` tail-diff updates + `.cachedCount(4)`.
  - Replaced repeated per-row allocations in `SessionList` and `SettingsHub` with `@Computed` getters.
  - Converted `HarmonyNativeHost` cache/storage I/O to true async `@kit.CoreFileKit` with per-path write
    serialization queue + singleton cached `cryptoFramework.Random`.
- **Bundle & HAP shrinking**:
  - Minified `t3runtime.js` by default (`minifyWhitespace + minifyIdentifiers`, keeping `minifySyntax: false`
    for `es2abc` `for(yield* ...;;)` safety), shrinking `t3runtime.js` `3,635.5 KB -> 1,727.7 KB` (-52.5%).
  - Added `--release` mode to `tools/dev-build.mjs`, shrinking `ets/modules.abc` `9.23 MB -> 5.62 MB` (-39.1%)
    and signed HAP `10.52 MB -> 5.71 MB` (-45.7%). Verified `0.0% CPU` idle & background on 13" Tablet emulator with 0 crashes.

### Phase 7 — Full-Screen Immersion, Remote Images, Live Usage, Reactive Settings & Compact Tool Strips ✅
- **Native Edge-to-Edge Full-Screen Immersion**:
  - `EntryAbility` calls `setWindowLayoutFullScreen(true)` + `setImmersiveModeEnabledState(true)` inside `windowStage.loadContent` callback, listens to `avoidAreaChange` (`TYPE_SYSTEM` + `TYPE_NAVIGATION_INDICATOR` + `TYPE_CUTOUT` + `TYPE_KEYBOARD`), and syncs status bar icon contrast dynamically on Light/Dark/Welcome/Lightbox states.
- **Image Viewing & Lightbox (`runtime.ts`, `RemoteImageCard.ets`, `ImageLightbox.ets`, `MarkdownView.ets`, `ThreadTimeline.ets`)**:
  - Added `T3Runtime.resolveAssetImageUrl` calling `WS_METHODS.assetsCreateUrl` for user image `attachment`s, assistant Markdown `media-file` paths, and `draft-workspace-file` paths with 20-min LRU cache.
  - Native ArkUI `Image` rendering with loading/retry + full-screen `ImageLightbox` (`1× / 2.2×` zoom). Verified live on `Mate 90 Pro` rendering real local Windows screenshots embedded in chat history.
- **Live Usage Limits + Cost & Tokens Analytics (`projectors.ts`, `runtime.ts`, `ForgeStore.ets`, `UsageDashboard.ets`)**:
  - Fixed `projectServerOverview` to extract quota windows from both `providers[].usageLimits.windows[]` and `usageLimitSources[].accounts[]` with reset countdowns, plus `getUsageLimits(envId, forceRefresh)` (`server.refreshProviders({ limitsOnly: true })`).
  - Added `getUsageAnalytics(envId, days)` wired to `WS_METHODS.serverGetUsageSummary` with `24h / 7d / 30d / 90d` spend, total/input/output/cache tokens, session counts, per-provider & per-model breakdowns. Verified live (`Antigravity` quotas + `$267.88 / 698.02M tokens`).
- **Reactive i18n & Client Settings (`I18n.ets`, `ClientPreferencePages.ets`, `ThemeSettings.ets`, `SettingsHub.ets`, `SessionList.ets`, `Stores.ets`)**:
  - Built `@kit.LocalizationKit` auto-detecting reactive `tr(en, zh)` + `formatDisplayTimestamp()`.
  - Fixed ArkUI V2 static-`ForEach` & by-value `@Builder` reactivity bugs in Language, Speech Language, Color Scheme, Theme Swatches, Navigation Tabs, and Bottom/Desktop Tab Bars so every setting updates immediately.
  - Wired `workingShelfEnabled` (dedicated top `运行中` shelf), `confirmThreadDelete`/`confirmThreadArchive` (2-tap inline confirmation), `followUpBehavior` (`dispatchMode: steer | queue`), `timestampFormat` (`12-hour / 24-hour`), and `usageLimitsShowUsed`.
- **Ultra-Compact Default-Collapsed Tool & Thinking Strips (`projectors.ts`, `ThreadTimeline.ets`)**:
  - Coalesced consecutive `thinking` + `tool` items between messages into a single ~24vp borderless inline strip (`✎ 7 tools 5 reads · 1 edit · 1 cmd ▸`), collapsed by default with tap-to-expand details.
- **Verification**: 30/30 Node smoke tests PASS, Release signed HAP `5.84 MB` (0 errors), verified live on both `Mate 90 Pro` phone and `MatePad Pro 13` tablet with 0 new crashes.

### Phase 8 — Real-Device Polish, Localization, Queue UI, Collapsible Panes, Icon & Interactive Questions ✅
- **Dynamic Reasoning Effort, Draft & Scroll Preservation, Transitions & Native Voice Input**:
  - Replaced hardcoded effort lists with live server `modelCapabilityProfiles` (`low` / `medium` / `high` / `xhigh` / `max`), filtered synthetic `"Background task completed."` messages into collapsed activity strips, added persistent per-thread `ComposerDraftStore`, preserved scroll state across tab/settings transitions, added smooth ArkUI transitions, and integrated on-device HarmonyOS **`CoreSpeechKit`** (`recognitionMode: 0`) voice dictation (`VoiceInputManager.ets`).
- **Complete Chinese Localization**:
  - Localized all 28 `.ets` files across `chats`, `workspace`, `forge`, `settings`, `t3runtime`, and `entry`, including all 11 live server settings pages and reactive runtime status/tool/effort/time formatters (`I18n.ets`).
- **Queued Messages UI (`QueuedMessagesBar.ets`)**:
  - Full official-parity queued message tray with inline Composer edit banner, live Queue/Steer toggle, Send Now / Promote / Reorder / Remove / Resume Queue controls, and `activeRunId` fix excluding queued runs.
- **Collapsible Sidebars (`WorkspaceShell.ets`, `SettingsHub.ets`, `Index.ets`)**:
  - Added smooth 220ms collapsible left sidebar & right inspector toggles for tablet and foldable layouts with fixed-width inner columns so content never squishes during animation.
- **Official Layered App Icon (`layered_image.json`)**:
  - Generated 1024×1024 HarmonyOS NEXT layered icon (`background.png` + 3D beveled `T3` `foreground.png` with `HarmonyOS Sans` badge in the bottom-right `2/3` safe zone) plus 512×512 `startIcon.png`.
- **Interactive Question & Approval Cards (`PendingUserInputCard.ets`, `ApprovalCard.ets`, `projectors.ts`)**:
  - Fixed v2 protocol projection to join `runtimeRequests[]` against `turnItems` (`user_input_request` & `approval_request`) by `requestId`, added resolved `question_answer` history rows in `ThreadTimeline`, and docked collapsible `PendingUserInputCard` (single/multi-select, custom answers, `dismissUserInput`) + `ApprovalCard` directly above the Composer.
- **Verification**: 37/37 offline Node smoke tests PASS, Release signed HAP `6.31 MB` (0 errors), live-verified on real HarmonyOS NEXT phone and tablet.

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
