<p align="center">
  <img src="products/entry/src/main/resources/base/media/startIcon.png" alt="T3 Code HarmonyOS" width="112" height="112" />
</p>

<h1 align="center">T3 Code — HarmonyOS</h1>

<p align="center">
  A native <strong>HarmonyOS NEXT</strong> remote-control client for the
  <a href="https://github.com/pingdotgg/t3code">T3 Code</a> coding-agent server.<br/>
  Pure ArkUI V2 UI driven by the official <code>@t3tools/client-runtime</code> connection graph.
</p>

<p align="center">
  <a href="https://github.com/YurunTao/t3code-harmony/releases"><img src="https://img.shields.io/github/downloads/YurunTao/t3code-harmony/total?style=flat-square&amp;logo=github" alt="Downloads" /></a>
  <a href="https://github.com/YurunTao/t3code-harmony/releases/latest"><img src="https://img.shields.io/github/v/release/YurunTao/t3code-harmony?style=flat-square" alt="Latest Release" /></a>
  <a href="LICENSE"><img src="https://img.shields.io/github/license/YurunTao/t3code-harmony?style=flat-square" alt="License" /></a>
  <img src="https://img.shields.io/badge/HarmonyOS-NEXT%20API%2012%2B-0A59F7?style=flat-square" alt="HarmonyOS NEXT" />
</p>

---

## Download & Install (下载与侧载安装)

Pre-built **unsigned Release `.hap`** packages are published on [GitHub Releases](https://github.com/YurunTao/t3code-harmony/releases/latest) (following HarmonyOS NEXT open-source distribution conventions such as ClashBox — signed debug HAPs are tied to individual developer certificates and device UDIDs).

You can sign and sideload `T3Code-HarmonyOS-v*-unsigned.hap` onto a phone, foldable, or tablet using:
- **[Auto-Installer (小白调试助手)](https://github.com/likuai2010/auto-installer/releases)** (Windows / macOS / Linux)
- **[DevEco Testing](https://developer.huawei.com/consumer/cn/deveco-testing/)** (Huawei official tool)

> [!IMPORTANT]
> 华为签名服务器限制非中国大陆 IP；如果在海外网络环境下侧载签名，请确保访问华为签名服务时使用中国大陆网络环境。

> [!NOTE]
> 在 HarmonyOS NEXT 上使用自签名侧载的应用默认有效期为 **14 天**；完成[华为开发者实名认证](https://developer.huawei.com/consumer/cn/verified/enrollment)后，签名有效期可提升至 **180 天**。

---

## Highlights

- **Zero rewritten protocol**: Bundles the real upstream `@t3tools/client-runtime`, `@t3tools/contracts`, `@t3tools/shared`, `effect`, and `@noble/curves` ES256 DPoP relay signer into one minified ES2021 ESM module (`t3runtime.js`, ~1.7 MB) on top of a ~20-method HarmonyOS native host bridge.
- **One HAP for Phone, Foldable, Tablet & 2in1**:
  - Compact Phone (`<600vp`): bottom navigation bar, hierarchical back navigation (`onBackPress`), full-screen edge-to-edge immersion.
  - Foldable (`600–840vp`) & Tablet / 2in1 (`>=840vp`): responsive 2-pane / 3-pane `WorkspaceShell` with **collapsible left sidebar & right inspector** toggles and centered `680vp` overlays.
- **T3 Connect & Local Pairing**:
  - Direct local LAN pairing (`t3 pair` URL paste, manual Host + Code, or `@kit.ScanKit` QR scanner) with native `webSocket.connect(url, { header })` direct auth headers (`directWebSocketHeaders: true`).
  - **T3 Connect** cloud account sign-in via Google OAuth, GitHub OAuth (Huawei System Browser, zero GMS), and Email OTP / Password, plus cloud environment discovery and Host Request approvals.
- **Official Chat & Agent Workflow Parity**:
  - Virtualized 120Hz `ThreadTimeline` (`LazyForEach` + LRU-cached native Markdown renderer), compact default-collapsed Thinking & Tool Activity strips, Proposed Plan approval cards, and full-screen `ImageLightbox`.
  - **Interactive Question & Approval Cards**: docked `PendingUserInputCard` above the Composer (single/multi-select, custom answers, collapse pill, dismiss support) + `ApprovalCard` + resolved Q&A history in the timeline.
  - **Queued Messages**: live `QueuedMessagesBar`, inline Composer edit mode, and Queue / Steer dispatch switching.
  - **Dynamic Model & Reasoning Effort**: server-driven capability profiles (`low` / `medium` / `high` / `xhigh` / `max`), **star/favorite models** (with dedicated Favorites rail tab), **hide/manage unneeded models** persisted locally, **native image & file attachments** (`PhotoViewPicker` + `DocumentViewPicker`, auto HEIC/oversized → JPEG conversion, thumbnail preview strip), per-thread persistent drafts, single-instance flash-free Composer, and native HarmonyOS **`CoreSpeechKit`** on-device voice dictation.
- **Official Vector Icons & Native Haptics**: 52 official Tabler SVG icons matching `mobile-nitro`, smooth `ThreadTimeline` scroll-anchor stability (never jumps down while reading upward), and `@kit.SensorServiceKit` preset haptic feedback (including throttled streaming ticks).
- **Workspace & Forge**:
  - Git status & commit history, native LCS file Diff viewer with inline `"Comment to Agent"`, remote File Browser, live PTY Terminal, ArkWeb Preview, Pull Requests, Issues, Workflows, and live Usage Quotas + Cost/Token Analytics.
- **Full 21-Page Settings Hub & Localization**:
  - Searchable Master-Detail Settings Hub syncing both local client preferences and live server config (`server.getConfig` / `server.updateSettings`), 6 official OKLCH themes (`t3-code`, `t3-chat`, `grove`, `ocean`, `ember`, `iris`) in Light & Dark modes, and complete **Chinese / English** reactive localization (`@kit.LocalizationKit`).
- **Low-Power Native Runtime**: Event-driven `connection.createNetConnection()`, background suspension of WebSocket UI projections, async `@kit.CoreFileKit` I/O, and Release HAP signing (~6.3 MB).

---

## Architecture

```text
┌─ products/entry (HAP) ─────────────────────────────────────────────────────┐
│  EntryAbility (runtime start, edge-to-edge immersion, avoidArea, deeplink) │
│  pages/Index  (responsive WorkspaceShell + docked Request/Queue/Composer)  │
├─ feature HARs ─────────────────────────────────────────────────────────────┤
│  chats:     SessionList · ThreadTimeline · Composer · MarkdownView ·       │
│             PendingUserInputCard · ApprovalCard · QueuedMessagesBar ·      │
│             ModelPickerSheet · NewChatSheet · ImageLightbox                │
│  workspace: GitPanel · DiffReviewView · FileBrowser · TerminalView ·       │
│             PreviewView · WorkspaceStore                                   │
│  forge:     PullRequestList · IssueList · WorkflowView · UsageDashboard    │
│  settings:  SettingsHub · ClientPreferencePages · ServerSettingsPages ·    │
│             WelcomeScreen · T3ConnectScreen · PairingScreen ·              │
│             EnvironmentList · ThemeSettings                                │
├─ commons/uikit (HAR) ──────────────────────────────────────────────────────┤
│  Breakpoints.ets (compact / medium / expanded) · WorkspaceShell.ets        │
├─ commons/t3runtime (HAR) ──────────────────────────────────────────────────┤
│  src/main/js/t3runtime.js  ← bundled @t3tools/client-runtime + contracts   │
│  src/main/ets/                                                             │
│    HarmonyNativeHost.ets   ← NativeHost on HarmonyOS Kits (SDK API 12–26)  │
│    VoiceInputManager.ets   ← CoreSpeechKit on-device speech recognition    │
│    T3RuntimeClient.ets     ← ArkTS singleton facade                        │
│    store/{Theme,I18n,Preferences,DraftStore,ServerSettingsStore,Stores}.ets│
└────────────────────────────────────────────────────────────────────────────┘
```

---

## Prerequisites

| Requirement | Purpose |
| --- | --- |
| **DevEco Studio 5.0+** (HarmonyOS NEXT SDK API 12+, tested on SDK API 26) | Build, sign, and deploy the HAP |
| **Node.js 18+** | Run the esbuild bundler, smoke tests, and `tools/dev-build.mjs` |
| **Sibling `t3code` checkout** *(only needed when rebuilding `t3runtime.js`)* | `tools/bundle-client-runtime.mjs` resolves `@t3tools/*` from `../t3code-check/packages` (or `T3CODE_PACKAGES`) |
| **A running T3 Code server** (desktop / VPS) or **T3 Connect** account | Target environment to control remotely |

> `commons/t3runtime/src/main/js/t3runtime.js` is pre-bundled in the repository so you can open and build this project directly in DevEco Studio without needing the upstream monorepo.

---

## Quick Start

### 1. Build in DevEco Studio
1. Open the repository root in **DevEco Studio** and wait for hvigor sync.
2. Configure signing (*File → Project Structure → Signing Configs → Automatically generate signature*).
3. Run the `entry` module on a HarmonyOS NEXT phone, foldable, tablet, or emulator.

### 2. Command-line build helper (`tools/dev-build.mjs`)

```powershell
# Assemble Release signed HAP
node tools/dev-build.mjs --release

# Rebuild t3runtime.js + run all offline Node smoke tests + assemble Release HAP
node tools/dev-build.mjs --rebuild-bundle --release

# Build & cover-install (-r) to a connected device via hdc
node tools/dev-build.mjs --release --device <device-id> --install
```

### 3. Rebuilding `t3runtime.js` from upstream T3 Code

```powershell
# Optional: point to your local t3code packages directory
$env:T3CODE_PACKAGES = "<workspace>/t3code-check/packages"

cd tools; npm install --ignore-scripts; cd ..
node tools/bundle-client-runtime.mjs        # minified production bundle (default)
node tools/smoke/bundle-smoke.mjs           # 37 offline runtime & projector checks
```

---

## Key Files

| Path | Role |
| --- | --- |
| `tools/bundle-client-runtime.mjs` | Bundles `@t3tools/client-runtime` → `commons/t3runtime/src/main/js/t3runtime.js` |
| `tools/dev-build.mjs` | One-command bundle / smoke test / `hvigorw assembleHap` / `hdc install -r` helper |
| `tools/smoke/bundle-smoke.mjs` | Offline Node smoke & projector regression tests |
| `runtime/src/nativeHost.ts` | Platform abstraction contract (~20 methods) |
| `runtime/src/ohos*.ts` | HarmonyOS adapters (WebSocket, HTTP, Crypto, AssetStore, Cache, Relay, Clerk, Themes) |
| `runtime/src/projectors.ts` | Pure-TS view-model projectors (Thread, Requests, Queue, Diff, Usage, Settings) |
| `runtime/src/runtime.ts` | `T3Runtime` Promise + callback facade over `ManagedRuntime` |
| `commons/t3runtime/src/main/ets/HarmonyNativeHost.ets` | `NativeHost` implementation on HarmonyOS Kits |
| `products/entry/src/main/ets/entryability/EntryAbility.ets` | App lifecycle, edge-to-edge immersion, deep links |
| `products/entry/src/main/ets/pages/Index.ets` | Adaptive root shell composing all feature HARs |

See [`docs/PROGRESS.md`](docs/PROGRESS.md) for the complete milestone and verification log.

---

## License

MIT. The bundled `@t3tools/*` runtime retains its upstream license from the [T3 Code](https://github.com/pingdotgg/t3code) repository.
