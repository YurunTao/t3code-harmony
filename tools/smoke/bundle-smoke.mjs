/**
 * Node smoke test for the bundled HarmonyOS client runtime.
 *
 * Proves, without a device or a server:
 *   1. the bundle imports cleanly (the whole @t3tools/client-runtime surface we use — connection,
 *      operations, state/shell, state/threads, relay, authorization — resolves and evaluates);
 *   2. `T3Runtime.create` wires a native host and the full connection graph builds;
 *   3. the facade exposes its whole API;
 *   4. catalog reads and commands fail *gracefully* (catchable rejections) with no server / unknown
 *      environment, rather than crashing;
 *   5. `dispose()` releases the runtime.
 *
 *   node tools/smoke/bundle-smoke.mjs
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
  let appState = "active";
  const appListeners = new Set();
  return {
    setAppState(next) {
      appState = next;
      for (const fn of appListeners) fn(next);
    },
    log() {},
    async request() {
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
    currentAppState: () => appState,
    onAppStateChange(fn) {
      appListeners.add(fn);
      return { remove: () => appListeners.delete(fn) };
    },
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
      label: "Smoke",
      deviceType: "mobile",
      os: "HarmonyOS",
      osVersion: "smoke",
      surface: "mobile",
      appVersion: "0.0.0",
    }),
    async openExternalUrl() {},
    async copyToClipboard() {},
  };
}

const FACADE_METHODS = [
  "openExternalUrl",
  "copyToClipboard",
  "initCloudAccount",
  "getCloudAccount",
  "watchCloudAccount",
  "startCloudOAuth",
  "completeCloudOAuth",
  "startCloudEmailSignIn",
  "completeCloudEmailSignIn",
  "signOutCloud",
  "refreshCloudEnvironments",
  "listCloudEnvironments",
  "connectCloudEnvironment",
  "deregisterCloudEnvironment",
  "listCloudHostRequests",
  "decideCloudHostRequest",
  "registerPairing",
  "listEnvironments",
  "watchEnvironments",
  "removeEnvironment",
  "retryEnvironment",
  "getShell",
  "watchShell",
  "watchShellView",
  "getThreadSnapshot",
  "watchThread",
  "watchThreadSnapshot",
  "sendMessage",
  "approvePlan",
  "stopThread",
  "resumeThreadQueue",
  "promoteQueuedRun",
  "cancelQueuedRun",
  "reorderQueuedRun",
  "editQueuedRun",
  "createThread",
  "setThreadModel",
  "setThreadRuntimeMode",
  "setThreadInteractionMode",
  "renameThread",
  "visitThread",
  "respondToApproval",
  "respondToUserInput",
  "dismissUserInput",
  "deleteThread",
  "pinThread",
  "archiveThread",
  "unarchiveThread",
  "settleThread",
  "unsettleThread",
  "getGitStatus",
  "getBranchCommits",
  "getThreadDiff",
  "getFileDiff",
  "listFiles",
  "readFile",
  "gitPull",
  "attachTerminal",
  "writeTerminal",
  "resizeTerminal",
  "closeTerminal",
  "listPreviews",
  "getServerOverview",
  "getUsageLimits",
  "getUsageAnalytics",
  "resolveAssetImageUrl",
  "listPullRequests",
  "listIssues",
  "watchWorkflows",
  "loadClientPreferencesJson",
  "saveClientPreferencesJson",
  "loadComposerDraftsJson",
  "saveComposerDraftsJson",
  "getCacheSizeBytes",
  "clearCacheFiles",
  "getDiagnosticsReport",
  "getServerSettings",
  "updateServerSettings",
  "refreshServerProviders",
  "startProviderAuth",
  "logoutProviderAuth",
  "updateProject",
  "deleteProject",
  "createProject",
  "watchScheduledTasks",
  "setScheduledTaskEnabled",
  "runScheduledTaskNow",
  "deleteScheduledTask",
  "createScheduledTask",
  "listArchivedThreads",
  "dispose",
];

async function rejectsGracefully(promise) {
  try {
    await promise;
    return false; // resolved when it should have failed
  } catch {
    return true; // rejected with a catchable error — what we want
  }
}

async function main() {
  process.stdout.write(`Importing bundle: ${path.relative(repoRoot, bundlePath)}\n`);
  const bundle = await import(pathToFileURL(bundlePath).href);

  check("bundle exports T3Runtime", typeof bundle.T3Runtime === "function");
  check("bundle exports setNativeHost", typeof bundle.setNativeHost === "function");
  check("bundle exports hasNativeHost", typeof bundle.hasNativeHost === "function");
  check("bundle exports installGlobals", typeof bundle.installGlobals === "function");
  check("bundle exports all 6 official themes", Array.isArray(bundle.OHOS_THEME_OPTIONS) && bundle.OHOS_THEME_OPTIONS.length === 6);
  const darkIris = bundle.resolveOhosTheme("iris", "dark");
  check("OKLCH theme resolves to hex sRGB", typeof darkIris.screen === "string" && darkIris.screen.startsWith("#") && typeof darkIris.userBubble === "string" && darkIris.userBubble.startsWith("#"));
  const mono = bundle.projectMonogram("t3code-harmony");
  check("projectMonogram produces initial & color", mono.initial === "T" && mono.foreground.startsWith("#"));

  check("bundle exports projectThreadView", typeof bundle.projectThreadView === "function");
  const sampleProjection = {
    id: "thread-qa",
    title: "Ask question test",
    runtimeRequests: [
      {
        id: "req-q-1",
        nodeId: "node-1",
        kind: "user_input",
        status: "pending",
        responseCapability: { type: "live" },
      },
      {
        id: "req-a-1",
        nodeId: "node-2",
        kind: "command",
        status: "pending",
        responseCapability: { type: "live" },
      },
      {
        id: "req-q-done",
        nodeId: "node-0",
        kind: "user_input",
        status: "resolved",
        responseCapability: { type: "live" },
        answers: { vis: "public" },
      },
    ],
    turnItems: [
      {
        id: "ti-0",
        type: "user_input_request",
        requestId: "req-q-done",
        questions: [
          {
            id: "vis",
            header: "Visibility",
            question: "Public or Private?",
            options: [
              { label: "Public repo", description: "Visible to all", value: "public" },
              { label: "Private repo", description: "Only you", value: "private" },
            ],
          },
        ],
      },
      {
        id: "ti-1",
        type: "user_input_request",
        requestId: "req-q-1",
        responseMode: "message",
        questions: [
          {
            id: "q1",
            header: "Repo visibility",
            question: "Choose visibility",
            multiSelect: true,
            minSelections: 1,
            allowCustomAnswer: true,
            options: [
              { label: "Private", description: "Private repo", value: "priv" },
              { label: "Public", description: "Public repo", value: "pub" },
            ],
          },
        ],
      },
      {
        id: "ti-2",
        type: "approval_request",
        requestId: "req-a-1",
        requestKind: "command",
        appName: "Git Push",
        prompt: "git push origin main",
        reason: "Requires network write",
        options: [
          { decision: "accept", label: "Allow once" },
          { decision: "decline", label: "Decline" },
        ],
      },
    ],
    visibleTurnItems: [
      {
        sourceItemId: "ti-0",
        item: {
          id: "ti-0",
          type: "user_input_request",
          requestId: "req-q-done",
          questions: [
            {
              id: "vis",
              header: "Visibility",
              question: "Public or Private?",
              options: [
                { label: "Public repo", description: "Visible to all", value: "public" },
                { label: "Private repo", description: "Only you", value: "private" },
              ],
            },
          ],
        },
      },
    ],
  };
  const qaView = bundle.projectThreadView(sampleProjection, "thread-qa");
  const pendingQ = qaView.pendingRequests.find((r) => r.requestId === "req-q-1");
  const pendingA = qaView.pendingRequests.find((r) => r.requestId === "req-a-1");
  const resolvedQa = qaView.items.find((it) => it.kind === "question_answer");
  check(
    "projectThreadView joins user_input_request turnItem questions onto pendingRequests",
    pendingQ !== undefined &&
      pendingQ.kind === "user_input" &&
      pendingQ.questions.length === 1 &&
      pendingQ.questions[0].options.length === 2 &&
      pendingQ.questions[0].options[0].value === "priv" &&
      pendingQ.questions[0].multiSelect === true &&
      pendingQ.dismissible === true &&
      pendingQ.canRespond === true,
  );
  check(
    "projectThreadView joins approval_request turnItem prompt/reason/options onto pendingRequests",
    pendingA !== undefined &&
      pendingA.title === "Git Push" &&
      pendingA.detail === "git push origin main" &&
      pendingA.reason === "Requires network write" &&
      pendingA.options.length === 2,
  );
  check(
    "projectThreadView projects resolved user_input_request as question_answer history item",
    resolvedQa !== undefined && resolvedQa.subtitle.includes("Public repo"),
  );

  const { T3Runtime, hasNativeHost } = bundle;
  const host = createStubHost();
  const runtime = T3Runtime.create(host);
  check("T3Runtime.create builds the runtime", runtime instanceof T3Runtime);
  check("hasNativeHost() is true after create", hasNativeHost() === true);

  const missing = FACADE_METHODS.filter((name) => typeof runtime[name] !== "function");
  check("facade exposes its full API", missing.length === 0, missing.length ? `missing: ${missing.join(", ")}` : "");

  // listEnvironments forces the connection graph to build; a fresh catalog is empty.
  let environments;
  let listError;
  try {
    environments = await runtime.listEnvironments();
  } catch (error) {
    listError = error;
    process.stdout.write(`        ${error instanceof Error ? error.stack : String(error)}\n`);
  }
  check("listEnvironments() builds the connection graph", listError === undefined && Array.isArray(environments));
  check("fresh catalog is empty", Array.isArray(environments) && environments.length === 0);

  // Commands / reads against an unknown environment must reject catchably, not crash the process.
  const fake = "env-does-not-exist";
  check("getShell(unknown) rejects gracefully", await rejectsGracefully(runtime.getShell(fake)));
  check("sendMessage(unknown) rejects gracefully", await rejectsGracefully(runtime.sendMessage(fake, "thread-x", "hi")));
  check("cancelQueuedRun(unknown) rejects gracefully", await rejectsGracefully(runtime.cancelQueuedRun(fake, "thread-x", "run-1")));
  check("promoteQueuedRun(unknown) rejects gracefully", await rejectsGracefully(runtime.promoteQueuedRun(fake, "thread-x", "run-2", "run-1")));
  check("getThreadSnapshot(unknown) rejects gracefully", await rejectsGracefully(runtime.getThreadSnapshot(fake, "thread-x")));
  check("getGitStatus(unknown) rejects gracefully", await rejectsGracefully(runtime.getGitStatus(fake, "/tmp")));
  check("listFiles(unknown) rejects gracefully", await rejectsGracefully(runtime.listFiles(fake, "/tmp")));
  check("listPullRequests(unknown) rejects gracefully", await rejectsGracefully(runtime.listPullRequests(fake)));
  check("listIssues(unknown) rejects gracefully", await rejectsGracefully(runtime.listIssues(fake)));
  check("getServerOverview(unknown) rejects gracefully", await rejectsGracefully(runtime.getServerOverview(fake)));
  check("getUsageAnalytics(unknown) rejects gracefully", await rejectsGracefully(runtime.getUsageAnalytics(fake, 7)));
  const directImg = await runtime.resolveAssetImageUrl(fake, { kind: "markdown", urlOrPath: "https://example.com/a.png" });
  check("resolveAssetImageUrl passes through https URLs", directImg === "https://example.com/a.png");
  check("getServerSettings(unknown) rejects gracefully", await rejectsGracefully(runtime.getServerSettings(fake)));
  check("listArchivedThreads(unknown) rejects gracefully", await rejectsGracefully(runtime.listArchivedThreads(fake)));

  await runtime.saveClientPreferencesJson('{"theme":"dark","baseFontSize":16}');
  const prefJson = await runtime.loadClientPreferencesJson();
  check("client preferences persist round-trip", prefJson === '{"theme":"dark","baseFontSize":16}');
  await runtime.saveComposerDraftsJson('{"thread-1":"hello draft"}');
  const draftJson = await runtime.loadComposerDraftsJson();
  check("composer drafts persist round-trip", draftJson === '{"thread-1":"hello draft"}');
  const diag = await runtime.getDiagnosticsReport();
  check("getDiagnosticsReport returns structured text", typeof diag === "string" && diag.includes("T3 Code HarmonyOS Diagnostics"));
  const cacheBytes = await runtime.getCacheSizeBytes();
  check("getCacheSizeBytes returns number", typeof cacheBytes === "number" && cacheBytes >= 0);

  // watchEnvironments deduplicates unchanged snapshots & cleanly unsubscribes on background/dispose.
  let envEmissions = 0;
  const stopEnvWatch = runtime.watchEnvironments(() => {
    envEmissions += 1;
  });
  await new Promise((r) => setTimeout(r, 80));
  host.setAppState("background");
  host.setAppState("active");
  await new Promise((r) => setTimeout(r, 80));
  stopEnvWatch();
  check("watchEnvironments deduplicates idle emissions", envEmissions === 1, `got ${envEmissions}`);

  // watchShellView reports unknown environment error gracefully without throwing.
  let shellViewErr = null;
  const stopShellView = runtime.watchShellView(fake, (view) => {
    shellViewErr = view.error;
  });
  await new Promise((r) => setTimeout(r, 60));
  stopShellView();
  check("watchShellView(unknown) reports catchable error", typeof shellViewErr === "string" && shellViewErr.length > 0);

  let disposedOk = true;
  try {
    await runtime.dispose();
  } catch (error) {
    disposedOk = false;
    process.stdout.write(`        ${error instanceof Error ? error.stack : String(error)}\n`);
  }
  check("dispose() completes", disposedOk);

  process.stdout.write(
    failures === 0 ? "\nSMOKE OK — all checks passed\n" : `\nSMOKE FAIL — ${failures} check(s) failed\n`,
  );
  process.exit(failures === 0 ? 0 : 1);
}

main().catch((error) => {
  process.stdout.write(`\nSMOKE CRASH — ${error instanceof Error ? error.stack : String(error)}\n`);
  process.exit(1);
});
