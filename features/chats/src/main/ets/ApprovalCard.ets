/**
 * Approval / user-input card mounted on a timeline item that is awaiting a decision. Renders the
 * request text and Allow/Deny (or a free-text answer) affordances; the parent maps the decision to
 * `respondToApproval` / `respondToUserInput` on the facade. Structured request forms (choices,
 * `request_secret` fields) are Gate 0 refinements.
 */

import { themeStore, type ThreadItem } from "t3runtime";

@ComponentV2
export struct ApprovalCard {
  @Param item: ThreadItem | null = null;
  @Event onRespond: (decision: string) => void = (): void => {};

  build() {
    Column({ space: 8 }) {
      Text("Approval needed")
        .fontSize(12)
        .fontColor(themeStore.colors.warningForeground ?? themeStore.text)

      if (this.item !== null && this.item.text.length > 0) {
        Text(this.item.text)
          .fontSize(13)
          .fontColor(themeStore.text)
          .width("100%")
      }

      Row({ space: 8 }) {
        Button("Allow")
          .fontSize(13)
          .backgroundColor(themeStore.accent)
          .fontColor("#ffffff")
          .onClick(() => {
            this.onRespond("allow");
          })
        Button("Deny")
          .fontSize(13)
          .backgroundColor(themeStore.colors.errorSurface ?? themeStore.surface)
          .fontColor(themeStore.error)
          .onClick(() => {
            this.onRespond("deny");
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
