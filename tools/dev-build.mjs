/**
 * One-command HarmonyOS dev build helper for T3 Code Harmony.
 *
 * Usage:
 *   node tools/dev-build.mjs                    # assembleHap (debug) using DevEco Studio 26 toolchain
 *   node tools/dev-build.mjs --release          # assembleHap (release: strips debug info & compresses HAP)
 *   node tools/dev-build.mjs --rebuild-bundle   # rebuild t3runtime.js + run smoke tests + assembleHap
 *   node tools/dev-build.mjs --install          # assembleHap + hdc install -r + launch EntryAbility
 *   node tools/dev-build.mjs --device <id> --install
 */

import { spawnSync } from "node:child_process";
import fs from "node:fs";
import path from "node:path";
import { fileURLToPath } from "node:url";

const toolsDir = path.dirname(fileURLToPath(import.meta.url));
const repoRoot = path.resolve(toolsDir, "..");

const args = process.argv.slice(2);
const rebuildBundle = args.includes("--rebuild-bundle");
const release = args.includes("--release");
const install = args.includes("--install");
const deviceFlagIndex = args.indexOf("--device");
const deviceId = deviceFlagIndex >= 0 && args[deviceFlagIndex + 1] ? args[deviceFlagIndex + 1] : "";

const devEcoHome = process.env.DEVECO_HOME || "C:\\Program Files\\Huawei\\DevEco Studio";
if (!fs.existsSync(devEcoHome)) {
  console.error(`DevEco Studio not found at "${devEcoHome}". Set DEVECO_HOME and retry.`);
  process.exit(1);
}

const isWin = process.platform === "win32";
const sep = path.delimiter;
const nodeBinDir = path.join(devEcoHome, "tools", "node");
const ohpmBinDir = path.join(devEcoHome, "tools", "ohpm", "bin");
const hvigorBinDir = path.join(devEcoHome, "tools", "hvigor", "bin");
const toolchainsDir = path.join(devEcoHome, "sdk", "default", "openharmony", "toolchains");

const env = {
  ...process.env,
  DEVECO_SDK_HOME: path.join(devEcoHome, "sdk"),
  JAVA_HOME: path.join(devEcoHome, "jbr"),
  PATH: [nodeBinDir, ohpmBinDir, hvigorBinDir, toolchainsDir, process.env.PATH || ""].join(sep),
};

const nodeBin = isWin ? path.join(nodeBinDir, "node.exe") : "node";
// hvigorBinDir is prepended to env.PATH above; invoke bare `hvigorw.bat` so cmd.exe does not split spaces in `Program Files`.
const hvigorBin = isWin ? "hvigorw.bat" : "hvigorw";
const hdcBin = isWin ? path.join(toolchainsDir, "hdc.exe") : "hdc";

function runStep(label, command, commandArgs) {
  console.log(`\n==> ${label}`);
  const isBatch = isWin && /\.(bat|cmd)$/i.test(command);
  const result = isBatch
    ? spawnSync("cmd.exe", ["/d", "/s", "/c", command, ...commandArgs], {
        cwd: repoRoot,
        env,
        stdio: "inherit",
        shell: false,
      })
    : spawnSync(command, commandArgs, {
        cwd: repoRoot,
        env,
        stdio: "inherit",
        shell: false,
      });
  if (result.error) {
    console.error(`Failed to launch ${command}:`, result.error.message);
    process.exit(1);
  }
  if (result.status !== 0) {
    process.exit(result.status ?? 1);
  }
}

if (rebuildBundle) {
  runStep("Rebuilding t3runtime.js bundle", nodeBin, ["tools/bundle-client-runtime.mjs"]);
  runStep("Running offline runtime smoke tests", nodeBin, ["tools/smoke/bundle-smoke.mjs"]);
}

// hvigor incremental cache may skip CompileArkTS when only HAR .js files change; clean on --rebuild-bundle.
const buildModeArgs = release ? ["-p", "buildMode=release"] : [];
const hvigorTasks = rebuildBundle
  ? ["clean", "assembleHap", ...buildModeArgs, "--no-daemon"]
  : ["assembleHap", ...buildModeArgs, "--no-daemon"];
runStep(`Assembling HarmonyOS HAP (hvigorw ${hvigorTasks.join(" ")})`, hvigorBin, hvigorTasks);

const outDir = path.join(repoRoot, "products", "entry", "build", "default", "outputs", "default");
const signedHap = path.join(outDir, "entry-default-signed.hap");
const unsignedHap = path.join(outDir, "entry-default-unsigned.hap");

if (fs.existsSync(signedHap)) {
  const sizeMb = (fs.statSync(signedHap).size / (1024 * 1024)).toFixed(2);
  console.log(`\n==> Signed HAP ready: ${signedHap} (${sizeMb} MB)`);
} else if (fs.existsSync(unsignedHap)) {
  const sizeMb = (fs.statSync(unsignedHap).size / (1024 * 1024)).toFixed(2);
  console.log(`\n==> Unsigned HAP ready: ${unsignedHap} (${sizeMb} MB)`);
  console.log(
    "    Note: HarmonyOS emulators/devices require a signed HAP. Enable Automatic Signing in DevEco Studio (File -> Project Structure -> Signing Configs) to produce entry-default-signed.hap.",
  );
}

if (install) {
  if (!fs.existsSync(signedHap)) {
    console.error(
      `Cannot install: "${signedHap}" does not exist. Open the project in DevEco Studio, enable Signing Configs -> Automatically generate signature, and re-run.`,
    );
    process.exit(1);
  }
  const hdcPrefix = deviceId ? ["-t", deviceId] : [];
  runStep("Installing signed HAP via hdc", hdcBin, [...hdcPrefix, "install", "-r", signedHap]);
  runStep("Launching EntryAbility (com.t3code.harmony)", hdcBin, [
    ...hdcPrefix,
    "shell",
    "aa",
    "start",
    "-a",
    "EntryAbility",
    "-b",
    "com.t3code.harmony",
  ]);
}
