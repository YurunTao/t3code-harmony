/**
 * Generates the placeholder PNG icons the Stage model requires (AppScope app icon + entry start icon).
 * These are solid-color stand-ins so the project builds out of the box; replace them with real brand
 * assets in DevEco Studio before shipping. Pure Node (zlib + a hand-rolled CRC32), no native deps.
 *
 *   node tools/generate-icons.mjs
 */

import { deflateSync } from "node:zlib";
import { mkdirSync } from "node:fs";
import path from "node:path";
import { fileURLToPath } from "node:url";

const toolsDir = path.dirname(fileURLToPath(import.meta.url));
const repoRoot = path.resolve(toolsDir, "..");

// ---- CRC32 ----
const CRC_TABLE = (() => {
  const table = new Uint32Array(256);
  for (let n = 0; n < 256; n += 1) {
    let c = n;
    for (let k = 0; k < 8; k += 1) {
      c = c & 1 ? 0xedb88320 ^ (c >>> 1) : c >>> 1;
    }
    table[n] = c >>> 0;
  }
  return table;
})();

function crc32(bytes) {
  let crc = 0xffffffff;
  for (const byte of bytes) {
    crc = CRC_TABLE[(crc ^ byte) & 0xff] ^ (crc >>> 8);
  }
  return (crc ^ 0xffffffff) >>> 0;
}

function chunk(type, data) {
  const length = Buffer.alloc(4);
  length.writeUInt32BE(data.length, 0);
  const typeAndData = Buffer.concat([Buffer.from(type, "ascii"), data]);
  const crc = Buffer.alloc(4);
  crc.writeUInt32BE(crc32(typeAndData), 0);
  return Buffer.concat([length, typeAndData, crc]);
}

/** Encode a solid-color RGBA PNG. */
function solidPng(size, r, g, b, a = 255) {
  const signature = Buffer.from([0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a]);

  const ihdr = Buffer.alloc(13);
  ihdr.writeUInt32BE(size, 0);
  ihdr.writeUInt32BE(size, 4);
  ihdr[8] = 8; // bit depth
  ihdr[9] = 6; // color type: RGBA
  ihdr[10] = 0; // compression
  ihdr[11] = 0; // filter
  ihdr[12] = 0; // interlace

  // Raw scanlines: each row prefixed with filter byte 0.
  const rowLength = 1 + size * 4;
  const raw = Buffer.alloc(rowLength * size);
  for (let y = 0; y < size; y += 1) {
    const rowStart = y * rowLength;
    raw[rowStart] = 0; // filter: none
    for (let x = 0; x < size; x += 1) {
      const offset = rowStart + 1 + x * 4;
      // Subtle vertical gradient so the placeholder is not a flat block.
      const shade = 1 - (y / size) * 0.25;
      raw[offset] = Math.round(r * shade);
      raw[offset + 1] = Math.round(g * shade);
      raw[offset + 2] = Math.round(b * shade);
      raw[offset + 3] = a;
    }
  }

  const idat = deflateSync(raw, { level: 9 });
  return Buffer.concat([
    signature,
    chunk("IHDR", ihdr),
    chunk("IDAT", idat),
    chunk("IEND", Buffer.alloc(0)),
  ]);
}

const targets = [
  { file: "AppScope/resources/base/media/app_icon.png", size: 512, color: [0x1f, 0x6f, 0x5c] },
  { file: "products/entry/src/main/resources/base/media/app_icon.png", size: 512, color: [0x1f, 0x6f, 0x5c] },
  { file: "products/entry/src/main/resources/base/media/startIcon.png", size: 512, color: [0x1f, 0x6f, 0x5c] },
];

for (const target of targets) {
  const absolute = path.join(repoRoot, target.file);
  mkdirSync(path.dirname(absolute), { recursive: true });
  const [r, g, b] = target.color;
  const png = solidPng(target.size, r, g, b);
  const { writeFileSync } = await import("node:fs");
  writeFileSync(absolute, png);
  process.stdout.write(`wrote ${target.file} (${png.length} bytes)\n`);
}
