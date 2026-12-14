/**
 * Official runtime request cards (`PendingApprovalCard` + `PendingUserInputCard` parity):
 *  - Approval requests: eyebrow, bold title, scrollable monospace command/detail, warning reason,
 *    and full-width rounded-14 buttons for every server-provided option (`Allow once`, `Allow session`, `Decline`).
 *  - User Input questions (`kind === "user_input"`): renders each question, tappable option pills with
 *    descriptions, custom free-text field, and "Submit answers" CTA.
 */

import {
  localizeApprovalOption,
  themeStore,
  tr,
  type PendingApprovalOptionView,
  type PendingQuestionOptionView,
  type PendingRuntimeRequestView,
  type PendingUserQuestionView,
} from "t3runtime";

@ComponentV2
export struct ApprovalCard {
  @Param request: PendingRuntimeRequestView | null = null;
  @Event onRespond: (requestId: string, decision: string) => void = (): void => {};
  @Event onSubmitUserInput: (requestId: string, answers: Object) => void = (): void => {};

  @Local selectedOptions: Record<string, string> = {};
  @Local customAnswers: Record<string, string> = {};
  @Local responding: boolean = false;

  private isSelected(questionId: string, label: string): boolean {
    return this.selectedOptions[questionId] === label;
  }

  private pickOption(questionId: string, label: string): void {
    const next: Record<string, string> = {};
    const keys = Object.keys(this.selectedOptions);
    for (let i = 0; i < keys.length; i++) {
      next[keys[i]] = this.selectedOptions[keys[i]];
    }
    next[questionId] = label;
    this.selectedOptions = next;
  }

  private setCustomAnswer(questionId: string, value: string): void {
    const next: Record<string, string> = {};
    const keys = Object.keys(this.customAnswers);
    for (let i = 0; i < keys.length; i++) {
      next[keys[i]] = this.customAnswers[keys[i]];
    }
    next[questionId] = value;
    this.customAnswers = next;
  }

  private submitQuestions(): void {
    if (this.request === null || this.responding) {
      return;
    }
    const answers: Record<string, Object> = {};
    for (let i = 0; i < this.request.questions.length; i++) {
      const q = this.request.questions[i];
      const custom = (this.customAnswers[q.id] ?? "").trim();
      const picked = this.selectedOptions[q.id] ?? "";
      if (custom.length > 0) {
        answers[q.id] = custom;
      } else if (picked.length > 0) {
        answers[q.id] = picked;
      } else if (q.options.length > 0) {
        answers[q.id] = q.options[0].label;
      }
    }
    this.responding = true;
    this.onSubmitUserInput(this.request.requestId, answers);
  }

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
    if (this.request !== null) {
      Column({ space: 10 }) {
        Text(
          this.request.kind === "user_input"
            ? tr("INPUT NEEDED", "需要你的回复")
            : tr("APPROVAL NEEDED", "需要审批确认"),
        )
          .fontSize(11)
          .fontWeight(FontWeight.Bold)
          .fontColor(this.request.kind === "user_input" ? themeStore.p.input : themeStore.p.warningForeground)
          .width("100%")

        Text(this.request.title.length > 0 ? this.request.title : tr("Approval needed", "需要审批确认"))
          .fontSize(17)
          .fontWeight(FontWeight.Bold)
          .fontColor(themeStore.p.foreground)
          .width("100%")

        if (this.request.kind === "user_input" && this.request.questions.length > 0) {
          ForEach(this.request.questions, (q: PendingUserQuestionView) => {
            Column({ space: 8 }) {
              if (q.header.length > 0) {
                Text(q.header)
                  .fontSize(12)
                  .fontWeight(FontWeight.Medium)
                  .fontColor(themeStore.p.muted)
                  .width("100%")
              }
              Text(q.question)
                .fontSize(15)
                .lineHeight(21)
                .fontColor(themeStore.p.foreground)
                .width("100%")

              if (q.options.length > 0) {
                Column({ space: 6 }) {
                  ForEach(q.options, (opt: PendingQuestionOptionView) => {
                    Column({ space: 2 }) {
                      Row({ space: 8 }) {
                        Text(this.isSelected(q.id, opt.label) ? "●" : "○")
                          .fontSize(13)
                          .fontColor(
                            this.isSelected(q.id, opt.label) ? themeStore.p.primary : themeStore.p.muted,
                          )
                        Text(opt.label)
                          .fontSize(14)
                          .fontWeight(FontWeight.Medium)
                          .fontColor(themeStore.p.foreground)
                          .layoutWeight(1)
                      }
                      .width("100%")
                      if (opt.description.length > 0) {
                        Text(opt.description)
                          .fontSize(12)
                          .fontColor(themeStore.p.muted)
                          .width("100%")
                          .padding({ left: 20 })
                      }
                    }
                    .width("100%")
                    .padding(10)
                    .borderRadius(12)
                    .backgroundColor(
                      this.isSelected(q.id, opt.label) ? themeStore.p.threadSelected : themeStore.p.card,
                    )
                    .border({
                      width: 1,
                      color: this.isSelected(q.id, opt.label) ? themeStore.p.primary : themeStore.p.borderSubtle,
                    })
                    .onClick(() => {
                      this.pickOption(q.id, opt.label);
                    })
                  }, (opt: PendingQuestionOptionView) => `${q.id}-${opt.label}-${this.isSelected(q.id, opt.label) ? 1 : 0}`)
                }
                .width("100%")
              }

              TextInput({
                placeholder: tr("Or type a custom answer…", "或输入自定义回答…"),
                text: this.customAnswers[q.id] ?? "",
              })
                .width("100%")
                .height(42)
                .fontSize(14)
                .borderRadius(12)
                .backgroundColor(themeStore.p.inputBackground)
                .fontColor(themeStore.p.foreground)
                .placeholderColor(themeStore.p.placeholder)
                .onChange((v: string) => {
                  this.setCustomAnswer(q.id, v);
                })
            }
            .width("100%")
            .padding({ top: 4, bottom: 4 })
          }, (q: PendingUserQuestionView) => q.id)

          Button(this.responding ? tr("Submitting…", "提交中…") : tr("Submit answers", "提交回答"))
            .width("100%")
            .height(44)
            .fontSize(15)
            .fontWeight(FontWeight.Medium)
            .borderRadius(14)
            .backgroundColor(themeStore.p.primary)
            .fontColor(themeStore.p.primaryForeground)
            .enabled(!this.responding)
            .onClick(() => {
              this.submitQuestions();
            })
        } else {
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
            .constraintSize({ maxHeight: 150 })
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
                .enabled(!this.responding)
                .onClick(() => {
                  if (this.request !== null) {
                    this.responding = true;
                    this.onRespond(this.request.requestId, opt.decision);
                  }
                })
            }, (opt: PendingApprovalOptionView) => opt.decision)
          }
          .width("100%")
        }
      }
      .alignItems(HorizontalAlign.Start)
      .width("100%")
      .padding(16)
      .backgroundColor(themeStore.p.cardAlt)
      .borderRadius(20)
      .border({ width: 1, color: themeStore.p.border })
    }
  }
}
