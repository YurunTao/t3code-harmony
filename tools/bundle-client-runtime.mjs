/**
 * Bundles the HarmonyOS client runtime.
 *
 * Compiles `runtime/src/entry.ts` — and the entire `@t3tools/client-runtime` connection graph it pulls
 * in, resolved from the sibling `t3code-check` checkout through the `@t3tools/*` junctions in
 * `tools/node_modules` — into one self-contained ESM file that the ArkTS HAR imports directly.
 *
 * Usage:
 *   node tools/bundle-client-runtime.mjs            # readable bundle + sourcemap
 *   node tools/bundle-client-runtime.mjs --minify   # production bundle
 */

import { build } from "esbuild";
import path from "node:path";
import { fileURLToPath } from "node:url";

const toolsDir = path.dirname(fileURLToPath(import.meta.url));
const repoRoot = path.resolve(toolsDir, "..");
const nodeModules = path.join(toolsDir, "node_modules");
const outDir = path.join(repoRoot, "commons", "t3runtime", "src", "main", "js");
const entryPoint = path.join(repoRoot, "runtime", "src", "entry.ts");

const minify = process.argv.includes("--minify");

const result = await build({
  entryPoints: [entryPoint],
  outfile: path.join(outDir, "t3runtime.js"),
  bundle: true,
  format: "esm",
  target: "es2022",
  platform: "neutral",
  // Resolve bare specifiers (effect, gt-i18n, @noble/*, @t3tools/*) from tools/node_modules even when
  // the importing file lives outside this tree (the t3code-check checkout reached via junctions).
  nodePaths: [nodeModules],
  mainFields: ["module", "main"],
  conditions: ["import", "module", "browser", "default"],
  minify,
  sourcemap: !minify,
  logLevel: "info",
  metafile: true,
  legalComments: "none",
});

const outputs = result.metafile.outputs;
const jsOut = Object.keys(outputs).find((name) => name.endsWith(".js")) ?? Object.keys(outputs)[0];
const bytes = outputs[jsOut].bytes;
const kb = (bytes / 1024).toFixed(1);
process.stdout.write(`\nBundled ${path.basename(jsOut)} — ${kb} KB (${minify ? "minified" : "dev + sourcemap"})\n`);

// Top contributing inputs, so bundle growth is visible over time.
const inputSizes = Object.entries(result.metafile.inputs)
  .map(([input, info]) => ({ input, bytes: info.bytesInOutput ?? 0 }))
  .sort((a, b) => b.bytes - a.bytes)
  .slice(0, 12);
if (inputSizes.length > 0) {
  process.stdout.write("\nLargest inputs:\n");
  for (const { input, bytes: inputBytes } of inputSizes) {
    process.stdout.write(
      `  ${(inputBytes / 1024).toFixed(1).padStart(8)} KB  ${path.relative(repoRoot, input).replace(/\\/g, "/")}\n`,
    );
  }
}
