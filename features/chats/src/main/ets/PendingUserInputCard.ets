/**
 * Official-parity PendingUserInputCard docked above the Composer (`apps/mobile-nitro/RequestCards.tsx`):
 *  - Renders every structured question from `ask_question` / `user_input_request` turn items
 *  - Supports single-select (`● / ○`) and multi-select (`☑ / ☐` with `minSelections`)
 *  - Supports custom free-text answers (`allowCustomAnswer`, prefilled `initialAnswer`)
 *  - Collapsible to a compact floating pill (`N 个待回答问题 ▴`) so the thread stays readable
 *  - Supports `dismissible` requests ("跳过，暂不回答") and `not_resumable` warning banner
 *  - Submits exact `option.value ?? option.label.trim()` keyed by `question.id`
 */

import {
  hapticsManager,
  themeStore,
  tr,
  type PendingQuestionOptionView,
  type PendingRuntimeRequestView,
  type PendingUserQuestionView,
} from "t3runtime";
import { T3Icon } from "uikit";

@ComponentV2
export struct PendingUserInputCard {
  @Param request: PendingRuntimeRequestView | null = null;
  @Param busy: boolean = false;
  @Param maxCardHeight: number = 420;
  @Event onSubmit: (requestId: string, answers: Object) => void = (): void => {};
  @Event onDismiss: (requestId: string) => void = (): void => {};

  @Local collapsed: boolean = false;
  @Local selectedValues: Record<string, string[]> = {};
  @Local customAnswers: Record<string, string> = {};
  @Local trackedRequestId: string = "";

  @Monitor("request")
  onRequestChanged(): void {
    this.syncForRequest();
  }

  aboutToAppear(): void {
    this.syncForRequest();
  }

  private syncForRequest(): void {
    const req = this.request;
    const nextId = req !== null ? req.requestId : "";
    if (nextId === this.trackedRequestId) {
      return;
    }
    this.trackedRequestId = nextId;
    this.collapsed = false;
    this.selectedValues = {};
    const initialCustom: Record<string, string> = {};
    if (req !== null) {
      for (let i = 0; i < req.questions.length; i++) {
        const q = req.questions[i];
        if (q.allowCustomAnswer && q.initialAnswer.length > 0) {
          initialCustom[q.id] = q.initialAnswer;
        }
      }
    }
    this.customAnswers = initialCustom;
  }

  private optionValue(opt: PendingQuestionOptionView): string {
    return opt.value.length > 0 ? opt.value : opt.label.trim();
  }

  private hasCustomText(q: PendingUserQuestionView): boolean {
    if (!q.allowCustomAnswer) {
      return false;
    }
    return (this.customAnswers[q.id] ?? "").trim().length > 0;
  }

  private isOptionSelected(q: PendingUserQuestionView, opt: PendingQuestionOptionView): boolean {
    if (this.hasCustomText(q)) {
      return false;
    }
    const val = this.optionValue(opt);
    const list = this.selectedValues[q.id];
    if (list === undefined) {
      return false;
    }
    for (let i = 0; i < list.length; i++) {
      if (list[i] === val) {
        return true;
      }
    }
    return false;
  }

  private toggleOption(q: PendingUserQuestionView, opt: PendingQuestionOptionView): void {
    if (this.busy || (this.request !== null && !this.request.canRespond)) {
      return;
    }
    hapticsManager.selection();
    const val = this.optionValue(opt);
    const nextSelected: Record<string, string[]> = {};
    const keys = Object.keys(this.selectedValues);
    for (let i = 0; i < keys.length; i++) {
      nextSelected[keys[i]] = this.selectedValues[keys[i]];
    }

    if (q.multiSelect) {
      const current = nextSelected[q.id] ?? [];
      const updated: string[] = [];
      let existed = false;
      for (let i = 0; i < current.length; i++) {
        if (current[i] === val) {
          existed = true;
        } else {
          updated.push(current[i]);
        }
      }
      if (!existed) {
        updated.push(val);
      }
      nextSelected[q.id] = updated;
    } else {
      nextSelected[q.id] = [val];
    }
    this.selectedValues = nextSelected;

    // Picking an offered option clears custom text for that question (matches upstream).
    if ((this.customAnswers[q.id] ?? "").length > 0) {
      const nextCustom: Record<string, string> = {};
      const cKeys = Object.keys(this.customAnswers);
      for (let i = 0; i < cKeys.length; i++) {
        nextCustom[cKeys[i]] = this.customAnswers[cKeys[i]];
      }
      nextCustom[q.id] = "";
      this.customAnswers = nextCustom;
    }
  }

  private setCustomAnswer(q: PendingUserQuestionView, value: string): void {
    if (!q.allowCustomAnswer) {
      return;
    }
    const nextCustom: Record<string, string> = {};
    const cKeys = Object.keys(this.customAnswers);
    for (let i = 0; i < cKeys.length; i++) {
      nextCustom[cKeys[i]] = this.customAnswers[cKeys[i]];
    }
    nextCustom[q.id] = value;
    this.customAnswers = nextCustom;

    // Typing a custom answer clears option pills for that question (matches upstream).
    if (value.trim().length > 0 && (this.selectedValues[q.id]?.length ?? 0) > 0) {
      const nextSelected: Record<string, string[]> = {};
      const sKeys = Object.keys(this.selectedValues);
      for (let i = 0; i < sKeys.length; i++) {
        if (sKeys[i] !== q.id) {
          nextSelected[sKeys[i]] = this.selectedValues[sKeys[i]];
        }
      }
      this.selectedValues = nextSelected;
    }
  }

  private resolveQuestionAnswer(q: PendingUserQuestionView): Object | null {
    const customTrimmed = q.allowCustomAnswer ? (this.customAnswers[q.id] ?? "").trim() : "";
    const minReq = q.minSelections > 0 ? q.minSelections : 1;
    const selectionsRequired = q.multiSelect && q.required && q.minSelections > 1;
    if (customTrimmed.length > 0 && !selectionsRequired) {
      return customTrimmed;
    }
    if (!q.required && q.options.length === 0) {
      return "";
    }
    const picked = this.selectedValues[q.id] ?? [];
    if (q.multiSelect) {
      if (picked.length === 0) {
        if (selectionsRequired) {
          return null;
        }
        if (customTrimmed.length > 0) {
          return customTrimmed;
        }
        return q.required ? null : ([] as string[]);
      }
      return picked.length >= minReq ? picked.slice() : null;
    }
    if (picked.length > 0) {
      return picked[0];
    }
    return customTrimmed.length > 0 ? customTrimmed : null;
  }

  private buildAnswers(): Record<string, Object> | null {
    const req = this.request;
    if (req === null || req.questions.length === 0) {
      return null;
    }
    const answers: Record<string, Object> = {};
    for (let i = 0; i < req.questions.length; i++) {
      const q = req.questions[i];
      const ans = this.resolveQuestionAnswer(q);
      if (ans === null) {
        if (!q.required) {
          continue;
        }
        return null;
      }
      answers[q.id] = ans;
    }
    return answers;
  }

  private canSubmit(): boolean {
    if (this.request === null || this.busy || !this.request.canRespond) {
      return false;
    }
    return this.buildAnswers() !== null;
  }

  private handleSubmit(): void {
    const req = this.request;
    if (req === null || this.busy || !req.canRespond) {
      return;
    }
    const answers = this.buildAnswers();
    if (answers === null) {
      return;
    }
    hapticsManager.impact();
    this.onSubmit(req.requestId, answers);
  }

  private questionHint(q: PendingUserQuestionView): string {
    const parts: string[] = [];
    if (q.multiSelect) {
      parts.push(
        q.minSelections > 1
          ? tr(`Select at least ${q.minSelections}`, `至少选择 ${q.minSelections} 项`)
          : tr("Select all that apply", "可多选"),
      );
    }
    if (!q.required) {
      parts.push(tr("Optional", "可选"));
    }
    return parts.join(" · ");
  }

  private collapsedPillText(): string {
    const count = this.request !== null ? this.request.questions.length : 1;
    return tr(
      count === 1 ? "1 question awaiting answer" : `${count} questions awaiting answers`,
      `${count} 个待回答问题`,
    );
  }

  build() {
    if (this.request !== null && this.request.questions.length > 0) {
      if (this.collapsed) {
        Row() {
          Row({ space: 8 }) {
            T3Icon({ name: "message_question", iconSize: 16, color: themeStore.p.input })

            Text(this.collapsedPillText())
              .fontSize(13)
              .fontWeight(FontWeight.Medium)
              .fontColor(themeStore.p.foreground)
              .maxLines(1)
              .textOverflow({ overflow: TextOverflow.Ellipsis })

            T3Icon({ name: "chevron_up", iconSize: 13, color: themeStore.p.muted })
          }
          .height(40)
          .padding({ left: 12, right: 14 })
          .borderRadius(20)
          .backgroundColor(themeStore.p.groupedCard)
          .border({ width: 1, color: themeStore.p.border })
          .shadow({ radius: 14, color: "#26000000", offsetX: 0, offsetY: 4 })
          .onClick(() => {
            hapticsManager.tap();
            this.collapsed = false;
          })
        }
        .width("100%")
        .justifyContent(FlexAlign.Center)
        .padding({ left: 12, right: 12, top: 4, bottom: 4 })
      } else {
        Column({ space: 10 }) {
          // Header bar with eyebrow + collapse button
          Row({ space: 8 }) {
            Text(tr("INPUT NEEDED", "需要你的回复"))
              .fontSize(11)
              .fontWeight(FontWeight.Bold)
              .fontColor(themeStore.p.input)
              .layoutWeight(1)

            if (this.request.questions.length > 1) {
              Text(tr(`${this.request.questions.length} questions`, `${this.request.questions.length} 个问题`))
                .fontSize(11)
                .fontColor(themeStore.p.muted)
            }

            Row({ space: 3 }) {
              Text(tr("Collapse", "收起"))
                .fontSize(12)
                .fontColor(themeStore.p.secondary)
              T3Icon({ name: "chevron_down", iconSize: 12, color: themeStore.p.secondary })
            }
            .height(26)
            .padding({ left: 10, right: 8 })
            .borderRadius(13)
            .alignItems(VerticalAlign.Center)
            .backgroundColor(themeStore.p.subtle)
            .onClick(() => {
              hapticsManager.tap();
              this.collapsed = true;
            })
          }
          .width("100%")
          .alignItems(VerticalAlign.Center)

          if (!this.request.canRespond) {
            Text(
              tr(
                "The provider process for this request is no longer available. Stop or restart the run to continue.",
                "该提问对应的运行会话已不可恢复，请停止或重新发起对话。",
              ),
            )
              .fontSize(13)
              .lineHeight(18)
              .fontColor(themeStore.p.warningForeground)
              .width("100%")
          }

          Scroll() {
            Column({ space: 14 }) {
              ForEach(this.request.questions, (q: PendingUserQuestionView, qIdx: number) => {
                Column({ space: 8 }) {
                  if (q.header.length > 0 && q.header.trim() !== q.question.trim()) {
                    Text(q.header)
                      .fontSize(12)
                      .fontWeight(FontWeight.Medium)
                      .fontColor(themeStore.p.secondary)
                      .width("100%")
                  }

                  Text(
                    this.request !== null && this.request.questions.length > 1
                      ? `${qIdx + 1}. ${q.question}`
                      : q.question,
                  )
                    .fontSize(15)
                    .fontWeight(FontWeight.Medium)
                    .lineHeight(22)
                    .fontColor(themeStore.p.foreground)
                    .width("100%")

                  if (this.questionHint(q).length > 0) {
                    Text(this.questionHint(q))
                      .fontSize(12)
                      .fontColor(themeStore.p.muted)
                      .width("100%")
                  }

                  if (q.options.length > 0) {
                    Column({ space: 6 }) {
                      ForEach(q.options, (opt: PendingQuestionOptionView) => {
                        Column({ space: 4 }) {
                          Row({ space: 10 }) {
                            Text(
                              q.multiSelect
                                ? (this.isOptionSelected(q, opt) ? "☑" : "☐")
                                : (this.isOptionSelected(q, opt) ? "●" : "○"),
                            )
                              .fontSize(15)
                              .fontColor(
                                this.isOptionSelected(q, opt) ? themeStore.p.primary : themeStore.p.muted,
                              )

                            Column({ space: 2 }) {
                              Text(opt.label)
                                .fontSize(14)
                                .fontWeight(FontWeight.Medium)
                                .lineHeight(20)
                                .fontColor(themeStore.p.foreground)
                                .width("100%")

                              if (opt.description.length > 0 && opt.description !== opt.label) {
                                Text(opt.description)
                                  .fontSize(12)
                                  .lineHeight(17)
                                  .fontColor(themeStore.p.muted)
                                  .width("100%")
                              }
                            }
                            .alignItems(HorizontalAlign.Start)
                            .layoutWeight(1)

                            if (this.isOptionSelected(q, opt)) {
                              T3Icon({ name: "check", iconSize: 16, color: themeStore.p.primary })
                            }
                          }
                          .width("100%")
                          .alignItems(VerticalAlign.Center)

                          if (opt.preview.length > 0) {
                            Text(opt.preview)
                              .fontSize(12)
                              .lineHeight(17)
                              .fontFamily("monospace")
                              .fontColor(themeStore.p.secondary)
                              .width("100%")
                              .padding(8)
                              .borderRadius(8)
                              .backgroundColor(themeStore.p.codeBackground)
                          }
                        }
                        .width("100%")
                        .padding({ left: 12, right: 12, top: 10, bottom: 10 })
                        .borderRadius(14)
                        .backgroundColor(
                          this.isOptionSelected(q, opt) ? themeStore.p.threadSelected : themeStore.p.card,
                        )
                        .border({
                          width: this.isOptionSelected(q, opt) ? 1.5 : 1,
                          color: this.isOptionSelected(q, opt) ? themeStore.p.primary : themeStore.p.borderSubtle,
                        })
                        .opacity(this.busy || (this.request !== null && !this.request.canRespond) ? 0.55 : 1)
                        .onClick(() => {
                          this.toggleOption(q, opt);
                        })
                      }, (opt: PendingQuestionOptionView) => `${q.id}-${this.optionValue(opt)}-${this.isOptionSelected(q, opt) ? 1 : 0}`)
                    }
                    .width("100%")
                  }

                  if (q.allowCustomAnswer) {
                    TextInput({
                      placeholder: tr("Or type a custom answer…", "或输入自定义回答…"),
                      text: this.customAnswers[q.id] ?? "",
                    })
                      .width("100%")
                      .height(42)
                      .fontSize(14)
                      .borderRadius(12)
                      .padding({ left: 12, right: 12 })
                      .backgroundColor(themeStore.p.inputBackground)
                      .fontColor(themeStore.p.foreground)
                      .placeholderColor(themeStore.p.placeholder)
                      .border({ width: 1, color: themeStore.p.inputBorder })
                      .enabled(!this.busy && (this.request === null || this.request.canRespond))
                      .onChange((v: string) => {
                        this.setCustomAnswer(q, v);
                      })
                      .onSubmit(() => {
                        if (this.canSubmit()) {
                          this.handleSubmit();
                        }
                      })
                  }
                }
                .width("100%")
                .alignItems(HorizontalAlign.Start)
              }, (q: PendingUserQuestionView) => `${this.request?.requestId ?? ""}-${q.id}`)
            }
            .width("100%")
            .padding({ bottom: 2 })
          }
          .width("100%")
          .constraintSize({ maxHeight: Math.max(180, this.maxCardHeight - 120) })
          .scrollBar(BarState.Auto)

          // Footer actions: Submit + optional Dismiss
          Column({ space: 6 }) {
            Button(this.busy ? tr("Submitting…", "提交中…") : tr("Submit answers", "提交回答"))
              .width("100%")
              .height(44)
              .fontSize(15)
              .fontWeight(FontWeight.Medium)
              .borderRadius(14)
              .backgroundColor(this.canSubmit() ? themeStore.p.primary : themeStore.p.secondaryFill)
              .fontColor(this.canSubmit() ? themeStore.p.primaryForeground : themeStore.p.muted)
              .enabled(this.canSubmit())
              .onClick(() => {
                this.handleSubmit();
              })

            if (this.request.dismissible) {
              Button(tr("Dismiss without answering", "跳过，暂不回答"))
                .width("100%")
                .height(36)
                .fontSize(13)
                .fontColor(themeStore.p.secondary)
                .backgroundColor(Color.Transparent)
                .enabled(!this.busy)
                .onClick(() => {
                  if (this.request !== null) {
                    hapticsManager.warning();
                    this.onDismiss(this.request.requestId);
                  }
                })
            }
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
}
