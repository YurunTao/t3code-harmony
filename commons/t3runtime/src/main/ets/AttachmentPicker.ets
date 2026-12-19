/**
 * Native HarmonyOS NEXT image & file attachment picker backed by:
 *  - `@kit.MediaLibraryKit` (`photoAccessHelper.PhotoViewPicker`) — zero storage permission needed
 *  - `@kit.CoreFileKit` (`picker.DocumentViewPicker` + `fileIo` + `fileUri`) — zero storage permission needed
 *  - `@kit.ImageKit` (`image.createImageSource` / `createImagePacker`) — auto-converts Huawei HEIC/BMP/oversized
 *    photos into server-supported `image/jpeg` within the 10 MB contract limit
 *
 * Selected items are copied into `${cacheDir}/t3_attachments/` so previews and retries stay reliable
 * even after the system picker closes.
 */

import { common } from "@kit.AbilityKit";
import { fileIo as fs, fileUri, picker } from "@kit.CoreFileKit";
import { image } from "@kit.ImageKit";
import { photoAccessHelper } from "@kit.MediaLibraryKit";
import { util } from "@kit.ArkTS";
import { tr } from "./store/I18n.ets";

const MAX_IMAGE_BYTES: number = 10 * 1024 * 1024;
const MAX_FILE_BYTES: number = 50 * 1024 * 1024;
const MAX_IMAGE_EDGE: number = 2048;
const COPY_CHUNK_BYTES: number = 64 * 1024;

export interface DraftAttachmentItem {
  readonly id: string;
  readonly kind: "image" | "file";
  readonly name: string;
  readonly mimeType: string;
  readonly sizeBytes: number;
  /** Absolute path in app cache sandbox (used for HTTP upload via `fileIo`). */
  readonly localPath: string;
  /** `file://` URI for instant ArkUI `<Image>` thumbnail preview. */
  readonly localUri: string;
}

export function formatAttachmentFileSize(sizeBytes: number): string {
  if (sizeBytes <= 0) {
    return "0 B";
  }
  if (sizeBytes < 1024) {
    return `${sizeBytes} B`;
  }
  const kb = Math.max(1, Math.ceil(sizeBytes / 1024));
  if (kb < 1024) {
    return `${kb} KB`;
  }
  return `${(sizeBytes / (1024 * 1024)).toFixed(1)} MB`;
}

function isSupportedImageMime(mimeType: string): boolean {
  const lower = mimeType.toLowerCase();
  return (
    lower === "image/png" ||
    lower === "image/jpeg" ||
    lower === "image/webp" ||
    lower === "image/gif"
  );
}

function inferExtension(fileName: string): string {
  const dot = fileName.lastIndexOf(".");
  if (dot < 0 || dot === fileName.length - 1) {
    return "";
  }
  return fileName.slice(dot + 1).toLowerCase();
}

function inferMimeType(fileName: string): string {
  const ext = inferExtension(fileName);
  switch (ext) {
    case "jpg":
    case "jpeg":
      return "image/jpeg";
    case "png":
      return "image/png";
    case "webp":
      return "image/webp";
    case "gif":
      return "image/gif";
    case "heic":
    case "heif":
      return "image/heic";
    case "bmp":
      return "image/bmp";
    case "svg":
      return "image/svg+xml";
    case "pdf":
      return "application/pdf";
    case "txt":
    case "log":
      return "text/plain";
    case "md":
    case "markdown":
      return "text/markdown";
    case "csv":
      return "text/csv";
    case "json":
      return "application/json";
    case "xml":
      return "application/xml";
    case "html":
    case "htm":
      return "text/html";
    case "js":
    case "mjs":
    case "cjs":
      return "text/javascript";
    case "ts":
    case "tsx":
    case "mts":
    case "ets":
      return "text/plain";
    case "py":
      return "text/x-python";
    case "zip":
      return "application/zip";
    case "tar":
      return "application/x-tar";
    case "gz":
      return "application/gzip";
    case "doc":
      return "application/msword";
    case "docx":
      return "application/vnd.openxmlformats-officedocument.wordprocessingml.document";
    case "xls":
      return "application/vnd.ms-excel";
    case "xlsx":
      return "application/vnd.openxmlformats-officedocument.spreadsheetml.sheet";
    case "ppt":
      return "application/vnd.ms-powerpoint";
    case "pptx":
      return "application/vnd.openxmlformats-officedocument.presentationml.presentation";
    case "mp3":
      return "audio/mpeg";
    case "wav":
      return "audio/wav";
    case "mp4":
      return "video/mp4";
    default:
      return "application/octet-stream";
  }
}

function sanitizeFileName(raw: string, fallback: string): string {
  const cleaned = raw.replace(/[\\/:*?"<>|\u0000-\u001f]+/g, "_").trim();
  if (cleaned.length === 0) {
    return fallback;
  }
  return cleaned.length > 180 ? cleaned.slice(cleaned.length - 180) : cleaned;
}

function extractDisplayName(uri: string, fallback: string): string {
  const qIdx = uri.indexOf("?");
  const noQuery = qIdx >= 0 ? uri.slice(0, qIdx) : uri;
  const slash = noQuery.lastIndexOf("/");
  const tail = slash >= 0 ? noQuery.slice(slash + 1) : noQuery;
  try {
    return sanitizeFileName(decodeURIComponent(tail), fallback);
  } catch {
    return sanitizeFileName(tail, fallback);
  }
}

function replaceExtension(fileName: string, nextExt: string): string {
  const dot = fileName.lastIndexOf(".");
  const base = dot > 0 ? fileName.slice(0, dot) : fileName;
  return `${base}.${nextExt}`;
}

export class AttachmentPicker {
  private abilityContext: common.UIAbilityContext | undefined = undefined;
  private cacheDir: string = "";

  setContext(context?: common.UIAbilityContext, cacheDir?: string): void {
    if (context !== undefined) {
      this.abilityContext = context;
      if (this.cacheDir.length === 0) {
        this.cacheDir = context.cacheDir;
      }
    }
    if (cacheDir !== undefined && cacheDir.length > 0) {
      this.cacheDir = cacheDir;
    }
  }

  private ensureTempDir(): string {
    const base =
      this.cacheDir.length > 0
        ? this.cacheDir
        : this.abilityContext !== undefined
          ? this.abilityContext.cacheDir
          : "";
    if (base.length === 0) {
      throw new Error(tr("App cache directory is not ready.", "应用缓存目录未就绪"));
    }
    const dir = `${base}/t3_attachments`;
    try {
      if (!fs.accessSync(dir)) {
        fs.mkdirSync(dir, true);
      }
    } catch {
      fs.mkdirSync(dir, true);
    }
    return dir;
  }

  private copyFdToFile(srcFd: number, dstPath: string): number {
    let dstFile: fs.File | undefined = undefined;
    try {
      dstFile = fs.openSync(
        dstPath,
        fs.OpenMode.READ_WRITE | fs.OpenMode.CREATE | fs.OpenMode.TRUNC,
      );
      const buf = new ArrayBuffer(COPY_CHUNK_BYTES);
      let total = 0;
      while (true) {
        const read = fs.readSync(srcFd, buf, { offset: 0, length: COPY_CHUNK_BYTES });
        if (read <= 0) {
          break;
        }
        fs.writeSync(dstFile.fd, read === COPY_CHUNK_BYTES ? buf : buf.slice(0, read));
        total += read;
      }
      return total;
    } finally {
      if (dstFile !== undefined) {
        try {
          fs.closeSync(dstFile);
        } catch {
          // ignore
        }
      }
    }
  }

  private writeBytesToFile(dstPath: string, data: ArrayBuffer): void {
    let dstFile: fs.File | undefined = undefined;
    try {
      dstFile = fs.openSync(
        dstPath,
        fs.OpenMode.READ_WRITE | fs.OpenMode.CREATE | fs.OpenMode.TRUNC,
      );
      fs.writeSync(dstFile.fd, data);
    } finally {
      if (dstFile !== undefined) {
        try {
          fs.closeSync(dstFile);
        } catch {
          // ignore
        }
      }
    }
  }

  private async importImageUri(
    uri: string,
    dir: string,
    resizeImages: boolean,
  ): Promise<DraftAttachmentItem> {
    const id = util.generateRandomUUID(true);
    const rawName = extractDisplayName(uri, `image-${id.slice(0, 8)}.jpg`);
    const inferredMime = inferMimeType(rawName);
    const supported = isSupportedImageMime(inferredMime);

    let srcFile: fs.File | undefined = undefined;
    try {
      srcFile = fs.openSync(uri, fs.OpenMode.READ_ONLY);
      const stat = fs.statSync(srcFile.fd);
      const originalSize = stat.size;

      // Fast path: supported format already under 10 MB when resize is disabled.
      if (supported && originalSize > 0 && originalSize <= MAX_IMAGE_BYTES && !resizeImages) {
        const ext = inferExtension(rawName) || (inferredMime === "image/png" ? "png" : "jpg");
        const cachePath = `${dir}/${id}.${ext}`;
        const written = this.copyFdToFile(srcFile.fd, cachePath);
        return {
          id,
          kind: "image",
          name: rawName,
          mimeType: inferredMime,
          sizeBytes: written,
          localPath: cachePath,
          localUri: fileUri.getUriFromPath(cachePath),
        };
      }

      // Inspect dimensions & convert HEIC/BMP or oversized photos to JPEG.
      let src: image.ImageSource | undefined = undefined;
      try {
        src = image.createImageSource(srcFile.fd);
        const info = await src.getImageInfo();
        const w = info.size.width;
        const h = info.size.height;
        const maxEdge = Math.max(w, h);
        const needsResize = resizeImages && maxEdge > MAX_IMAGE_EDGE;
        const needsTranscode = !supported || originalSize > MAX_IMAGE_BYTES || needsResize;

        if (!needsTranscode && originalSize > 0 && originalSize <= MAX_IMAGE_BYTES) {
          const ext = inferExtension(rawName) || (inferredMime === "image/png" ? "png" : "jpg");
          const cachePath = `${dir}/${id}.${ext}`;
          const written = this.copyFdToFile(srcFile.fd, cachePath);
          return {
            id,
            kind: "image",
            name: rawName,
            mimeType: inferredMime,
            sizeBytes: written,
            localPath: cachePath,
            localUri: fileUri.getUriFromPath(cachePath),
          };
        }

        const scale = maxEdge > MAX_IMAGE_EDGE ? MAX_IMAGE_EDGE / maxEdge : 1;
        const targetW = Math.max(1, Math.round(w * scale));
        const targetH = Math.max(1, Math.round(h * scale));
        let pixelMap: image.PixelMap | undefined = undefined;
        let packer: image.ImagePacker | undefined = undefined;
        try {
          pixelMap = await src.createPixelMap({
            desiredSize: { width: targetW, height: targetH },
          });
          packer = image.createImagePacker();
          let packed = await packer.packToData(pixelMap, { format: "image/jpeg", quality: 88 });
          if (packed.byteLength > MAX_IMAGE_BYTES) {
            packed = await packer.packToData(pixelMap, { format: "image/jpeg", quality: 72 });
          }
          if (packed.byteLength > MAX_IMAGE_BYTES) {
            throw new Error(
              tr(`Image '${rawName}' exceeds the 10 MB limit.`, `图片「${rawName}」超过 10 MB 限制`),
            );
          }
          const cachePath = `${dir}/${id}.jpg`;
          this.writeBytesToFile(cachePath, packed);
          const finalName = replaceExtension(rawName, "jpg");
          return {
            id,
            kind: "image",
            name: finalName,
            mimeType: "image/jpeg",
            sizeBytes: packed.byteLength,
            localPath: cachePath,
            localUri: fileUri.getUriFromPath(cachePath),
          };
        } finally {
          if (packer !== undefined) {
            try {
              await packer.release();
            } catch {
              // ignore
            }
          }
          if (pixelMap !== undefined) {
            try {
              await pixelMap.release();
            } catch {
              // ignore
            }
          }
        }
      } finally {
        if (src !== undefined) {
          try {
            await src.release();
          } catch {
            // ignore
          }
        }
      }
    } finally {
      if (srcFile !== undefined) {
        try {
          fs.closeSync(srcFile);
        } catch {
          // ignore
        }
      }
    }
  }

  private async importFileUri(uri: string, dir: string, resizeImages: boolean): Promise<DraftAttachmentItem> {
    const id = util.generateRandomUUID(true);
    const rawName = extractDisplayName(uri, `file-${id.slice(0, 8)}`);
    const mimeType = inferMimeType(rawName);
    if (isSupportedImageMime(mimeType)) {
      return await this.importImageUri(uri, dir, resizeImages);
    }

    let srcFile: fs.File | undefined = undefined;
    try {
      srcFile = fs.openSync(uri, fs.OpenMode.READ_ONLY);
      const stat = fs.statSync(srcFile.fd);
      if (stat.size <= 0) {
        throw new Error(tr(`File '${rawName}' is empty.`, `文件「${rawName}」为空`));
      }
      if (stat.size > MAX_FILE_BYTES) {
        throw new Error(
          tr(`File '${rawName}' exceeds the 50 MB limit.`, `文件「${rawName}」超过 50 MB 限制`),
        );
      }
      const cachePath = `${dir}/${id}_${rawName}`;
      const written = this.copyFdToFile(srcFile.fd, cachePath);
      if (written <= 0) {
        this.discardFile(cachePath);
        throw new Error(tr(`Could not read '${rawName}'.`, `无法读取文件「${rawName}」`));
      }
      return {
        id,
        kind: "file",
        name: rawName,
        mimeType,
        sizeBytes: written,
        localPath: cachePath,
        localUri: fileUri.getUriFromPath(cachePath),
      };
    } finally {
      if (srcFile !== undefined) {
        try {
          fs.closeSync(srcFile);
        } catch {
          // ignore
        }
      }
    }
  }

  async pickImages(maxCount: number, resizeImages: boolean): Promise<DraftAttachmentItem[]> {
    const limit = Math.max(1, Math.min(20, maxCount));
    const options = new photoAccessHelper.PhotoSelectOptions();
    options.MIMEType = photoAccessHelper.PhotoViewMIMETypes.IMAGE_TYPE;
    options.maxSelectNumber = limit;
    const viewPicker = new photoAccessHelper.PhotoViewPicker();
    const result = await viewPicker.select(options);
    const uris = result?.photoUris ?? [];
    if (uris.length === 0) {
      return [];
    }
    const dir = this.ensureTempDir();
    const items: DraftAttachmentItem[] = [];
    for (let i = 0; i < uris.length; i++) {
      items.push(await this.importImageUri(uris[i], dir, resizeImages));
    }
    return items;
  }

  async pickFiles(maxCount: number, resizeImages: boolean): Promise<DraftAttachmentItem[]> {
    const limit = Math.max(1, Math.min(20, maxCount));
    const ctx = this.abilityContext;
    const docPicker =
      ctx !== undefined ? new picker.DocumentViewPicker(ctx) : new picker.DocumentViewPicker();
    const options = new picker.DocumentSelectOptions();
    options.maxSelectNumber = limit;
    const uris = await docPicker.select(options);
    if (!uris || uris.length === 0) {
      return [];
    }
    const dir = this.ensureTempDir();
    const items: DraftAttachmentItem[] = [];
    for (let i = 0; i < uris.length; i++) {
      items.push(await this.importFileUri(uris[i], dir, resizeImages));
    }
    return items;
  }

  discardFile(localPath: string): void {
    if (localPath.length === 0) {
      return;
    }
    try {
      if (fs.accessSync(localPath)) {
        fs.unlinkSync(localPath);
      }
    } catch {
      // best-effort cleanup
    }
  }
}

export const attachmentPicker: AttachmentPicker = new AttachmentPicker();
