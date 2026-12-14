/**
 * Native HarmonyOS remote / server-asset image card.
 *
 * Resolves `http(s)://`, `data:image/...`, message `attachment` IDs, and local server file paths
 * (`![caption](C:/.../img.png)` or `/abs/path.jpeg`) via `T3Runtime.resolveAssetImageUrl`
 * (`assets.createUrl` HMAC-signed URL), renders via native ArkUI `Image`, and opens full-screen
 * lightbox on tap.
 */

import { T3RuntimeClient, themeStore, tr } from "t3runtime";

@ComponentV2
export struct RemoteImageCard {
  @Param environmentId: string = "";
  @Param threadId: string = "";
  @Param cwd: string = "";
  @Param kind: "attachment" | "markdown" = "markdown";
  @Param urlOrPath: string = "";
  @Param attachmentId: string = "";
  @Param fileName: string = "";
  @Param mimeType: string = "";
  @Param caption: string = "";
  @Param maxHeight: number = 240;
  @Event onOpenFullScreen: (url: string, caption: string) => void = (): void => {};

  @Local resolvedUrl: string = "";
  @Local loading: boolean = true;
  @Local failed: boolean = false;
  private resolveSeq: number = 0;

  aboutToAppear(): void {
    this.resolveSource();
  }

  @Monitor("urlOrPath", "attachmentId", "environmentId", "threadId")
  onSourceChange(): void {
    this.resolveSource();
  }

  private resolveSource(): void {
    const seq = ++this.resolveSeq;
    const raw = this.urlOrPath.trim();
    if (raw.startsWith("https://") || raw.startsWith("http://") || raw.startsWith("data:image/")) {
      this.resolvedUrl = raw;
      this.loading = false;
      this.failed = false;
      return;
    }
    this.loading = true;
    this.failed = false;
    this.resolvedUrl = "";
    try {
      const rt = T3RuntimeClient.shared().getRuntime();
      rt.resolveAssetImageUrl(this.environmentId, {
        kind: this.kind,
        urlOrPath: raw,
        attachmentId: this.attachmentId.length > 0 ? this.attachmentId : undefined,
        fileName: this.fileName.length > 0 ? this.fileName : undefined,
        mimeType: this.mimeType.length > 0 ? this.mimeType : undefined,
        threadId: this.threadId.length > 0 ? this.threadId : undefined,
        cwd: this.cwd.length > 0 ? this.cwd : undefined,
      })
        .then((url: string | null) => {
          if (seq !== this.resolveSeq) {
            return;
          }
          if (url !== null && url.length > 0) {
            this.resolvedUrl = url;
            this.loading = false;
            this.failed = false;
          } else {
            this.loading = false;
            this.failed = true;
          }
        })
        .catch(() => {
          if (seq !== this.resolveSeq) {
            return;
          }
          this.loading = false;
          this.failed = true;
        });
    } catch {
      this.loading = false;
      this.failed = true;
    }
  }

  private displayLabel(): string {
    if (this.caption.length > 0) return this.caption;
    if (this.fileName.length > 0) return this.fileName;
    const normalized = this.urlOrPath.replace(/\\/g, "/");
    const slash = normalized.lastIndexOf("/");
    return slash >= 0 ? normalized.slice(slash + 1) : normalized;
  }

  build() {
    Column({ space: 4 }) {
      if (this.loading) {
        Row({ space: 8 }) {
          LoadingProgress().width(18).height(18).color(themeStore.p.primary)
          Text(tr("Loading image…", "正在加载图片…"))
            .fontSize(12)
            .fontColor(themeStore.p.muted)
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
        }
        .width("100%")
        .height(72)
        .padding({ left: 12, right: 12 })
        .borderRadius(12)
        .backgroundColor(themeStore.p.cardAlt)
        .border({ width: 1, color: themeStore.p.borderSubtle })
        .justifyContent(FlexAlign.Center)
        .alignItems(VerticalAlign.Center)
      } else if (!this.failed && this.resolvedUrl.length > 0) {
        Image(this.resolvedUrl)
          .width("100%")
          .constraintSize({ minHeight: 80, maxHeight: this.maxHeight })
          .objectFit(ImageFit.Contain)
          .borderRadius(12)
          .backgroundColor(themeStore.p.cardAlt)
          .border({ width: 1, color: themeStore.p.borderSubtle })
          .onError(() => {
            this.failed = true;
          })
          .onClick(() => {
            this.onOpenFullScreen(this.resolvedUrl, this.displayLabel());
          })

        if (this.caption.length > 0) {
          Text(this.caption)
            .fontSize(11)
            .fontColor(themeStore.p.muted)
            .maxLines(2)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
            .padding({ left: 4, right: 4 })
        }
      } else {
        Row({ space: 8 }) {
          Text("🖼")
            .fontSize(14)
          Text(`${this.displayLabel() || tr("Image", "图片")} · ${tr("Tap to retry", "点击重试")}`)
            .fontSize(12)
            .fontColor(themeStore.p.muted)
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
            .layoutWeight(1)
        }
        .width("100%")
        .padding({ left: 12, right: 12, top: 10, bottom: 10 })
        .borderRadius(12)
        .backgroundColor(themeStore.p.cardAlt)
        .border({ width: 1, color: themeStore.p.borderSubtle })
        .onClick(() => {
          this.resolveSource();
        })
      }
    }
    .width("100%")
    .alignItems(HorizontalAlign.Start)
  }
}
