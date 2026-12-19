/**
 * Official runtime approval card (`PendingApprovalCard` parity):
 *  - Renders tool / command / file / MCP approval requests with eyebrow, title,
 *    scrollable monospace detail, optional warning reason, `not_resumable` banner,
 *    and full-width rounded-14 action buttons (`Allow once`, `Allow session`, `Decline`).
 */

import {
  hapticsManager,
  localizeApprovalOption,
  themeStore,
  tr,
  type PendingApprovalOptionView,
  type PendingRuntimeRequestView,
} from "t3runtime";

@ComponentV2
export struct ApprovalCard {
  @Param request: PendingRuntimeRequestView | null = null;
  @Param busy: boolean = false;
  @Event onRespond: (requestId: string, decision: string) => void = (): void => {};

  private buttonBg(decision: string): string {
    if (decision === "accept") {
      return themeStore.p.primary;
    }
    if (decision === "decline" || decision === "cancel") {
      return themeStore.p.dangerBackground;
    }
    return themeStore.p.secondaryFill;
  }

  private buttonFg(decision: string): string {
    if (decision === "accept") {
      return themeStore.p.primaryForeground;
    }
    if (decision === "decline" || decision === "cancel") {
      return themeStore.p.danger;
    }
    return themeStore.p.secondaryFillForeground;
  }

  build() {
    if (this.request !== null && this.request.kind !== "user_input") {
      Column({ space: 10 }) {
        Text(tr("APPROVAL NEEDED", "需要审批确认"))
          .fontSize(11)
          .fontWeight(FontWeight.Bold)
          .fontColor(themeStore.p.warningForeground)
          .width("100%")

        Text(this.request.title.length > 0 ? this.request.title : tr("Approval needed", "需要审批确认"))
          .fontSize(17)
          .fontWeight(FontWeight.Bold)
          .fontColor(themeStore.p.foreground)
          .width("100%")

        if (this.request.detail.length > 0) {
          Scroll() {
            Text(this.request.detail)
              .fontSize(13)
              .lineHeight(19)
              .fontFamily("monospace")
              .fontColor(themeStore.p.secondary)
              .width("100%")
              .copyOption(CopyOptions.LocalDevice)
          }
          .constraintSize({ maxHeight: 140 })
          .width("100%")
          .padding(10)
          .borderRadius(12)
          .backgroundColor(themeStore.p.codeBackground)
        }

        if (this.request.reason.length > 0) {
          Text(this.request.reason)
            .fontSize(12)
            .lineHeight(17)
            .fontColor(themeStore.p.warningForeground)
            .width("100%")
        }

        if (!this.request.canRespond) {
          Text(
            tr(
              "The provider process for this request is no longer available. Stop or restart the run to continue.",
              "该审批对应的运行会话已不可恢复，请停止或重新发起对话。",
            ),
          )
            .fontSize(12)
            .lineHeight(17)
            .fontColor(themeStore.p.muted)
            .width("100%")
        }

        Column({ space: 8 }) {
          ForEach(this.request.options, (opt: PendingApprovalOptionView) => {
            Button(localizeApprovalOption(opt.decision, opt.label))
              .width("100%")
              .height(42)
              .fontSize(14)
              .fontWeight(FontWeight.Medium)
              .borderRadius(14)
              .backgroundColor(this.buttonBg(opt.decision))
              .fontColor(this.buttonFg(opt.decision))
              .enabled(!this.busy && (this.request === null || this.request.canRespond))
              .opacity(this.busy || (this.request !== null && !this.request.canRespond) ? 0.55 : 1)
              .onClick(() => {
                if (this.request !== null && !this.busy && this.request.canRespond) {
                  if (opt.decision === "decline" || opt.decision === "cancel") {
                    hapticsManager.warning();
                  } else {
                    hapticsManager.impact();
                  }
                  this.onRespond(this.request.requestId, opt.decision);
                }
              })
          }, (opt: PendingApprovalOptionView) => `${this.request?.requestId ?? ""}-${opt.decision}`)
        }
        .width("100%")
      }
      .alignItems(HorizontalAlign.Start)
      .width("100%")
      .padding(14)
      .backgroundColor(themeStore.p.cardAlt)
      .borderRadius(20)
      .border({ width: 1, color: themeStore.p.border })
    }
  }
}
