/**
 * Bundles the HarmonyOS client runtime.
 *
 * Compiles `runtime/src/entry.ts` — and the entire `@t3tools/client-runtime` connection graph it pulls
 * in, resolved from the sibling `t3code-check` checkout through the `@t3tools/*` junctions in
 * `tools/node_modules` — into one self-contained ESM file that the ArkTS HAR imports directly.
 *
 * Usage:
 *   node tools/bundle-client-runtime.mjs            # minified production bundle (default)
 *   node tools/bundle-client-runtime.mjs --dev      # readable bundle + sourcemap
 */

import { build } from "esbuild";
import { existsSync, mkdirSync, readFileSync, readdirSync, rmSync, symlinkSync } from "node:fs";
import path from "node:path";
import { fileURLToPath } from "node:url";

const toolsDir = path.dirname(fileURLToPath(import.meta.url));
const repoRoot = path.resolve(toolsDir, "..");
const nodeModules = path.join(toolsDir, "node_modules");
const outDir = path.join(repoRoot, "commons", "t3runtime", "src", "main", "js");
const entryPoint = path.join(repoRoot, "runtime", "src", "entry.ts");
const earlyPolyfillsPath = path.join(repoRoot, "runtime", "src", "earlyPolyfills.js");

// The @t3tools/* packages are resolved from a sibling t3code-check checkout. npm prunes junctions it
// does not own on every install, so recreate them here to keep the build self-healing.
const t3codePackages =
  process.env.T3CODE_PACKAGES ?? path.resolve(repoRoot, "..", "t3code-check", "packages");

function ensurePackageJunctions() {
  if (!existsSync(t3codePackages)) {
    throw new Error(
      `t3code-check packages not found at ${t3codePackages}. ` +
        `Clone the t3 repo next to this one, or set T3CODE_PACKAGES to its packages directory.`,
    );
  }
  const atTools = path.join(nodeModules, "@t3tools");
  mkdirSync(atTools, { recursive: true });
  let created = 0;
  for (const entry of readdirSync(t3codePackages, { withFileTypes: true })) {
    if (!entry.isDirectory()) continue;
    const target = path.join(t3codePackages, entry.name);
    const link = path.join(atTools, entry.name);
    if (existsSync(link)) continue;
    try {
      symlinkSync(target, link, "junction");
      created += 1;
    } catch (error) {
      // A stale junction (target moved) blocks creation; drop it and retry once.
      try {
        rmSync(link, { recursive: true, force: true });
        symlinkSync(target, link, "junction");
        created += 1;
      } catch {
        /* leave it; esbuild will report if a needed package is missing */
      }
    }
  }
  return created;
}

const minify = !process.argv.includes("--dev");

// Drop stale sourcemap when building minified output so hvigor never packs it.
const mapOutPath = path.join(outDir, "t3runtime.js.map");
if (minify && existsSync(mapOutPath)) {
  rmSync(mapOutPath, { force: true });
}

const created = ensurePackageJunctions();
if (created > 0) {
  process.stdout.write(`Recreated ${created} @t3tools package junction(s).\n`);
}

/**
 * ArkCompiler (`es2abc` / ArkJS) mishandles calls with >255 positional arguments into rest params
 * (`WsRpcGroup = RpcGroup.make(...275 rpcs)`). Chunk `RpcGroup.make(...)` into `<= 64`-arg `.add(...)`
 * chains at bundle time without modifying the upstream `t3code-check` checkout.
 */
const chunkLargeRpcGroupPlugin = {
  name: "ohos-chunk-large-rpc-group",
  setup(buildApi) {
    buildApi.onLoad({ filter: /packages[\\/]contracts[\\/]src[\\/]rpc\.ts$/ }, (args) => {
      const source = readFileSync(args.path, "utf8");
      const rewritten = source.replace(
        /RpcGroup\.make\(\s*([\s\S]*?)\s*\)/g,
        (match, inner) => {
          const items = inner
            .split(",")
            .map((part) => part.replace(/\/\/[^\n]*/g, "").trim())
            .filter(Boolean);
          if (items.length <= 64) return match;
          const chunks = [];
          for (let i = 0; i < items.length; i += 64) {
            chunks.push(items.slice(i, i + 64));
          }
          const head = `RpcGroup.make(\n  ${chunks[0].join(",\n  ")}\n)`;
          const tail = chunks
            .slice(1)
            .map((chunk) => `.add(\n  ${chunk.join(",\n  ")}\n)`)
            .join("");
          process.stdout.write(
            `Chunked RpcGroup.make(${items.length} args) into ${chunks.length} <=64-arg calls for ArkJS.\n`,
          );
          return `${head}${tail}`;
        },
      );
      return { contents: rewritten, loader: "ts" };
    });
  },
};

const result = await build({
  entryPoints: [entryPoint],
  outfile: path.join(outDir, "t3runtime.js"),
  bundle: true,
  format: "esm",
  plugins: [chunkLargeRpcGroupPlugin],
  // ES2021 lowers ES2022 class fields (e.g. bare `get;` / `set;` fields and `#private` fields)
  // that HarmonyOS es2abc misparses as getter/setter syntax.
  target: "es2021",
  platform: "neutral",
  // Resolve bare specifiers (effect, gt-i18n, @noble/*, @t3tools/*) from tools/node_modules even when
  // the importing file lives outside this tree (the t3code-check checkout reached via junctions).
  nodePaths: [nodeModules],
  mainFields: ["module", "main"],
  // No "browser" condition: the target is HarmonyOS ArkTS (not a browser), so packages must resolve
  // their isomorphic/default build. E.g. decode-named-character-reference would otherwise pick
  // index.dom.js, which calls `document.createElement` at module scope and crashes on load.
  conditions: ["import", "module", "default"],
  // Evaluate pure-JS TextEncoder/TextDecoder/AbortController/Blob/File/btoa/atob shims at line 1,
  // before effect's top-level `new TextEncoder()` initializers run on HarmonyOS ArkJS.
  banner: {
    js: readFileSync(earlyPolyfillsPath, "utf8"),
  },
  // Note: keep `minifySyntax: false` because esbuild's syntax minifier folds statements preceding
  // `while (true)` into `for (yield* ...; ;)`, which triggers an es2abc parser bug on HarmonyOS.
  minifyWhitespace: minify,
  minifyIdentifiers: minify,
  minifySyntax: false,
  treeShaking: true,
  drop: minify ? ["debugger"] : [],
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
