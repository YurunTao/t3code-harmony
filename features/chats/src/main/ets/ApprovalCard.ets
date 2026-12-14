/**
 * Approval / runtime-request card bound to a real `PendingRuntimeRequestView` (`requestId`).
 * Dispatches real `"accept"` / `"decline"` decisions to `T3Runtime.respondToApproval`.
 */

import { themeStore, type PendingRuntimeRequestView } from "t3runtime";

@ComponentV2
export struct ApprovalCard {
  @Param request: PendingRuntimeRequestView | null = null;
  @Event onRespond: (requestId: string, decision: string) => void = (): void => {};

  build() {
    if (this.request !== null) {
      Column({ space: 8 }) {
        Row({ space: 6 }) {
          Text(this.request.title.length > 0 ? this.request.title : "Approval needed")
            .fontSize(13)
            .fontWeight(FontWeight.Medium)
            .fontColor(themeStore.colors.warningForeground ?? themeStore.text)
            .layoutWeight(1)
          Text(this.request.kind)
            .fontSize(11)
            .fontColor(themeStore.textMuted)
        }
        .width("100%")

        if (this.request.detail.length > 0) {
          Text(this.request.detail)
            .fontSize(13)
            .fontFamily("monospace")
            .fontColor(themeStore.text)
            .width("100%")
        }

        Row({ space: 8 }) {
          Button("Allow")
            .fontSize(13)
            .backgroundColor(themeStore.accent)
            .fontColor("#ffffff")
            .onClick(() => {
              if (this.request !== null) {
                this.onRespond(this.request.requestId, "accept");
              }
            })
          Button("Deny")
            .fontSize(13)
            .backgroundColor(themeStore.colors.errorSurface ?? themeStore.surface)
            .fontColor(themeStore.error)
            .onClick(() => {
              if (this.request !== null) {
                this.onRespond(this.request.requestId, "decline");
              }
            })
        }
      }
      .alignItems(HorizontalAlign.Start)
      .width("100%")
      .padding(12)
      .backgroundColor(themeStore.colors.warningSurface ?? themeStore.surface)
      .borderRadius(8)
    }
  }
}
