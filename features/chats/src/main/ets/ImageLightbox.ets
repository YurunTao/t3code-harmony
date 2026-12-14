/**
 * Full-screen immersive image lightbox with zoom controls and safe-area insets.
 */

import { tr } from "t3runtime";
import { breakpointStore } from "uikit";

@ComponentV2
export struct ImageLightbox {
  @Param imageUrl: string = "";
  @Param caption: string = "";
  @Event onClose: () => void = (): void => {};

  @Local zoomScale: number = 1;

  private toggleZoom(): void {
    this.zoomScale = this.zoomScale > 1.2 ? 1 : 2.2;
  }

  build() {
    Column({ space: 0 }) {
      Row({ space: 10 }) {
        Text(this.caption.length > 0 ? this.caption : tr("Image Preview", "图片预览"))
          .fontSize(15)
          .fontWeight(FontWeight.Medium)
          .fontColor("#FFFFFF")
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
          .layoutWeight(1)

        Button(this.zoomScale > 1.2 ? "1×" : "2×")
          .fontSize(13)
          .height(34)
          .padding({ left: 12, right: 12, top: 0, bottom: 0 })
          .borderRadius(17)
          .backgroundColor("#26FFFFFF")
          .fontColor("#FFFFFF")
          .onClick(() => {
            this.toggleZoom();
          })

        Button("✕")
          .fontSize(15)
          .fontWeight(FontWeight.Bold)
          .width(34)
          .height(34)
          .padding(0)
          .borderRadius(17)
          .backgroundColor("#26FFFFFF")
          .fontColor("#FFFFFF")
          .onClick(() => {
            this.onClose();
          })
      }
      .width("100%")
      .padding({
        left: 16 + breakpointStore.leftInsetVp,
        right: 16 + breakpointStore.rightInsetVp,
        top: breakpointStore.topInsetVp + 10,
        bottom: 10,
      })

      Scroll() {
        Column() {
          Image(this.imageUrl)
            .width(this.zoomScale > 1.2 ? `${Math.round(this.zoomScale * 100)}%` : "100%")
            .objectFit(ImageFit.Contain)
            .onClick(() => {
              this.toggleZoom();
            })
        }
        .width("100%")
        .constraintSize({ minHeight: "100%" })
        .justifyContent(FlexAlign.Center)
        .alignItems(HorizontalAlign.Center)
      }
      .scrollable(this.zoomScale > 1.2 ? ScrollDirection.Free : ScrollDirection.None)
      .layoutWeight(1)
      .width("100%")
      .padding({ bottom: breakpointStore.bottomInsetVp + 12 })
    }
    .width("100%")
    .height("100%")
    .backgroundColor("#F2000000")
    .transition(
      TransitionEffect.OPACITY
        .combine(TransitionEffect.scale({ x: 0.94, y: 0.94 }))
        .animation({ duration: 180, curve: Curve.FastOutSlowIn }),
    )
  }
}
