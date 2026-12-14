/**
 * Official T3 Code floating Composer (`apps/mobile-nitro/src/features/thread/Composer.tsx`):
 *  - Rounded-22 elevated surface with subtle hairline border
 *  - Multiline auto-growing `TextArea`
 *  - Bottom control row: Model+Effort pill, Plan/Build toggle pill, Permissions badge, and circular
 *    Send (`↑`) / Stop (`■`) button (supports queueing/sending even while running if text is typed)
 */

import { preferencesStore, themeStore, tr } from "t3runtime";
import { breakpointStore } from "uikit";

function shortRuntimeLabel(mode: string): string {
  if (mode === "approval-required") {
    return tr("Ask", "询问");
  }
  if (mode === "auto-accept-edits") {
    return tr("Edits", "自动改文件");
  }
  if (mode === "auto") {
    return tr("Auto", "自动");
  }
  return tr("Full", "完全权限");
}

@ComponentV2
export struct Composer {
  @Param isRunning: boolean = false;
  @Param modelLabel: string = "";
  @Param effortLabel: string = "";
  @Param interactionMode: string = "default";
  @Param runtimeMode: string = "full-access";
  @Event onSend: (text: string) => void = (): void => {};
  @Event onStop: () => void = (): void => {};
  @Event onOpenModelPicker: () => void = (): void => {};
  @Event onTogglePlanMode: () => void = (): void => {};

  @Local draft: string = "";

  private submit(): void {
    const text = this.draft.trim();
    if (text.length === 0) {
      return;
    }
    this.onSend(text);
    this.draft = "";
  }

  private hasDraft(): boolean {
    return this.draft.trim().length > 0;
  }

  private effortSuffix(): string {
    if (this.effortLabel.length === 0) {
      return "";
    }
    if (preferencesStore.effortDisplay === "bars") {
      const low = this.effortLabel.toLowerCase();
      if (low === "low") return " · ▂";
      if (low === "medium") return " · ▂▄";
      if (low === "high") return " · ▂▄▆";
      return " · ▂▄▆█";
    }
    return ` · ${this.effortLabel}`;
  }

  private modelChipText(): string {
    const base = this.modelLabel.length > 0 ? this.modelLabel : "Model";
    return `${base}${this.effortSuffix()}`;
  }

  build() {
    Column() {
      Column({ space: 6 }) {
        TextArea({ placeholder: tr("Ask anything…", "输入消息…"), text: this.draft })
          .width("100%")
          .constraintSize({ minHeight: 40, maxHeight: 132 })
          .fontSize(themeStore.bodyFontSize)
          .lineHeight(themeStore.bodyFontSize + 6)
          .backgroundColor("transparent")
          .fontColor(themeStore.p.foreground)
          .placeholderColor(themeStore.p.placeholder)
          .enterKeyType(
            preferencesStore.composerEnterBehavior === "send" ? EnterKeyType.Send : EnterKeyType.NEW_LINE,
          )
          .padding({ left: 6, right: 6, top: 6, bottom: 2 })
          .onChange((value: string) => {
            this.draft = value;
          })
          .onSubmit(() => {
            if (preferencesStore.composerEnterBehavior === "send") {
              this.submit();
            }
          })

        Row({ space: 6 }) {
          // Model & Effort Picker chip
          Button() {
            Row({ space: 4 }) {
              Text(this.modelChipText())
                .fontSize(12)
                .fontWeight(FontWeight.Medium)
                .fontColor(themeStore.p.secondary)
                .maxLines(1)
                .textOverflow({ overflow: TextOverflow.Ellipsis })
              Text("▾")
                .fontSize(10)
                .fontColor(themeStore.p.muted)
            }
          }
          .height(30)
          .padding({ left: 10, right: 9, top: 0, bottom: 0 })
          .borderRadius(15)
          .backgroundColor(themeStore.p.cardAlt)
          .constraintSize({ maxWidth: 185 })
          .onClick(() => {
            this.onOpenModelPicker();
          })

          // Plan / Build toggle chip
          Button(this.interactionMode === "plan" ? tr("Plan", "计划") : tr("Build", "执行"))
            .fontSize(12)
            .fontWeight(FontWeight.Medium)
            .height(30)
            .padding({ left: 10, right: 10, top: 0, bottom: 0 })
            .borderRadius(15)
            .backgroundColor(
              this.interactionMode === "plan" ? `${themeStore.p.input}26` : themeStore.p.cardAlt,
            )
            .fontColor(
              this.interactionMode === "plan" ? themeStore.p.input : themeStore.p.secondary,
            )
            .onClick(() => {
              this.onTogglePlanMode();
            })

          // Runtime mode indicator chip (also opens picker)
          Button(shortRuntimeLabel(this.runtimeMode))
            .fontSize(11)
            .height(30)
            .padding({ left: 9, right: 9, top: 0, bottom: 0 })
            .borderRadius(15)
            .backgroundColor(themeStore.p.cardAlt)
            .fontColor(themeStore.p.muted)
            .onClick(() => {
              this.onOpenModelPicker();
            })

          Blank()

          // Stop button when running
          if (this.isRunning) {
            Button("■")
              .fontSize(13)
              .width(34)
              .height(34)
              .padding(0)
              .borderRadius(17)
              .backgroundColor(themeStore.p.dangerBackground)
              .fontColor(themeStore.p.danger)
              .onClick(() => {
                this.onStop();
              })
          }

          // Send button (enabled when draft has text, or always visible when idle)
          if (!this.isRunning || this.hasDraft()) {
            Button("↑")
              .fontSize(17)
              .fontWeight(FontWeight.Bold)
              .width(34)
              .height(34)
              .padding(0)
              .borderRadius(17)
              .enabled(this.hasDraft())
              .backgroundColor(
                this.hasDraft() ? themeStore.p.primary : themeStore.p.composerSendDisabled,
              )
              .fontColor(
                this.hasDraft() ? themeStore.p.primaryForeground : themeStore.p.tertiary,
              )
              .onClick(() => {
                this.submit();
              })
          }
        }
        .width("100%")
        .alignItems(VerticalAlign.Center)
      }
      .width("100%")
      .padding({ left: 10, right: 10, top: 6, bottom: 8 })
      .borderRadius(22)
      .backgroundColor(themeStore.p.composerSurface)
      .border({ width: 1, color: themeStore.p.composerBorder })
    }
    .width("100%")
    .padding({ left: 12, right: 12, top: 6, bottom: 10 + breakpointStore.inputBottomInsetVp })
    .backgroundColor(themeStore.p.screen)
  }
}
