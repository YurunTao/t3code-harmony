/**
 * Official T3 Code floating Composer (`apps/mobile-nitro/src/features/thread/Composer.tsx`):
 *  - Rounded-22 elevated surface with subtle hairline border
 *  - Multiline auto-growing `TextArea` with per-thread draft persistence (`composerDraftStore`)
 *  - Native HarmonyOS voice dictation button (`@kit.CoreSpeechKit` via `voiceInputManager`)
 *  - Bottom control row: Model+Effort pill, Plan/Build toggle pill, Permissions badge, Mic button,
 *    and circular Send (`↑`) / Stop (`■`) button
 */

import {
  composerDraftStore,
  localizeEffortChoice,
  preferencesStore,
  themeStore,
  tr,
  voiceInputManager,
  type QueuedRunView,
} from "t3runtime";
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

function formatEffortDisplay(raw: string): string {
  return localizeEffortChoice(raw, raw);
}

@ComponentV2
export struct Composer {
  @Param threadId: string = "";
  @Param isRunning: boolean = false;
  @Param modelLabel: string = "";
  @Param effortLabel: string = "";
  @Param interactionMode: string = "default";
  @Param runtimeMode: string = "full-access";
  @Param editingQueuedRun: QueuedRunView | null = null;
  @Event onSend: (text: string) => void = (): void => {};
  @Event onStop: () => void = (): void => {};
  @Event onOpenModelPicker: () => void = (): void => {};
  @Event onTogglePlanMode: () => void = (): void => {};
  @Event onSaveQueuedEdit: (runId: string, text: string) => void = (): void => {};
  @Event onCancelQueuedEdit: () => void = (): void => {};

  @Local draft: string = "";
  @Local listening: boolean = false;
  @Local voiceError: string = "";

  private baseDraftBeforeVoice: string = "";
  private syncedThreadId: string = "";
  private activeEditRunId: string = "";
  private stashedDraftBeforeEdit: string = "";

  aboutToAppear(): void {
    this.loadDraftForThread(this.threadId);
  }

  aboutToDisappear(): void {
    if (this.listening) {
      void voiceInputManager.cancel();
      this.listening = false;
    }
    if (this.syncedThreadId.length > 0) {
      const toPersist = this.activeEditRunId.length > 0 ? this.stashedDraftBeforeEdit : this.draft;
      composerDraftStore.setDraft(this.syncedThreadId, toPersist);
      composerDraftStore.flushNow();
    }
  }

  @Monitor("threadId")
  onThreadChanged(): void {
    if (this.listening) {
      void voiceInputManager.cancel();
      this.listening = false;
    }
    if (this.syncedThreadId.length > 0) {
      const toPersist = this.activeEditRunId.length > 0 ? this.stashedDraftBeforeEdit : this.draft;
      composerDraftStore.setDraft(this.syncedThreadId, toPersist);
    }
    this.activeEditRunId = "";
    this.stashedDraftBeforeEdit = "";
    this.voiceError = "";
    this.loadDraftForThread(this.threadId);
  }

  @Monitor("editingQueuedRun")
  onEditingQueuedRunChanged(): void {
    const next = this.editingQueuedRun;
    if (next !== null) {
      if (this.activeEditRunId.length === 0) {
        this.stashedDraftBeforeEdit = this.draft;
      }
      this.activeEditRunId = next.runId;
      this.draft = next.text;
    } else if (this.activeEditRunId.length > 0) {
      this.activeEditRunId = "";
      this.draft = this.stashedDraftBeforeEdit;
      this.stashedDraftBeforeEdit = "";
    }
  }

  private loadDraftForThread(tid: string): void {
    this.syncedThreadId = tid;
    this.draft = tid.length > 0 ? composerDraftStore.getDraft(tid) : "";
  }

  private updateDraft(next: string): void {
    this.draft = next;
    if (this.threadId.length > 0 && this.activeEditRunId.length === 0) {
      composerDraftStore.setDraft(this.threadId, next);
    }
  }

  private submit(): void {
    if (this.listening) {
      void voiceInputManager.stop();
      this.listening = false;
    }
    const text = this.draft.trim();
    if (text.length === 0) {
      return;
    }
    if (this.editingQueuedRun !== null) {
      const runId = this.editingQueuedRun.runId;
      this.activeEditRunId = "";
      this.draft = this.stashedDraftBeforeEdit;
      this.stashedDraftBeforeEdit = "";
      this.voiceError = "";
      this.onSaveQueuedEdit(runId, text);
      return;
    }
    this.onSend(text);
    this.voiceError = "";
    this.updateDraft("");
  }

  private inputPlaceholder(): string {
    if (this.editingQueuedRun !== null) {
      return tr("Edit queued message…", "编辑排队消息内容…");
    }
    if (this.isRunning) {
      return preferencesStore.followUpBehavior === "steer"
        ? tr("Steer the running agent…", "输入消息，实时引导当前智能体…")
        : tr("Queue a follow-up message…", "输入消息，当前回合结束后自动执行…");
    }
    return tr("Ask anything…", "输入消息…");
  }

  private toggleVoice(): void {
    if (this.listening) {
      this.listening = false;
      void voiceInputManager.stop();
      return;
    }
    this.voiceError = "";
    this.baseDraftBeforeVoice = this.draft;
    void voiceInputManager.start(
      (spoken: string, _isFinal: boolean) => {
        const base = this.baseDraftBeforeVoice;
        const sep =
          base.length > 0 && !base.endsWith(" ") && !base.endsWith("\n") && !base.endsWith("，") && !base.endsWith("。")
            ? " "
            : "";
        this.updateDraft(`${base}${sep}${spoken}`);
      },
      (isListening: boolean, err: string) => {
        this.listening = isListening;
        if (err.length > 0) {
          this.voiceError = err;
        }
      },
    );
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
      if (low === "minimal" || low === "low") return " · ▂";
      if (low === "medium") return " · ▂▄";
      if (low === "high") return " · ▂▄▆";
      return " · ▂▄▆█";
    }
    return ` · ${formatEffortDisplay(this.effortLabel)}`;
  }

  private modelChipText(): string {
    const base = this.modelLabel.length > 0 ? this.modelLabel : tr("Model", "模型");
    return `${base}${this.effortSuffix()}`;
  }

  build() {
    Column({ space: 4 }) {
      if (this.listening) {
        Row({ space: 8 }) {
          Column()
            .width(8)
            .height(8)
            .borderRadius(4)
            .backgroundColor(themeStore.p.danger)
          Text(tr("Listening… tap mic to stop", "正在聆听，说完后点麦克风停止…"))
            .fontSize(12)
            .fontWeight(FontWeight.Medium)
            .fontColor(themeStore.p.danger)
            .layoutWeight(1)
          Button(tr("Cancel", "取消"))
            .fontSize(11)
            .height(24)
            .padding({ left: 8, right: 8, top: 0, bottom: 0 })
            .borderRadius(10)
            .backgroundColor(themeStore.p.cardAlt)
            .fontColor(themeStore.p.muted)
            .onClick(() => {
              this.listening = false;
              void voiceInputManager.cancel();
              this.updateDraft(this.baseDraftBeforeVoice);
            })
        }
        .width("100%")
        .padding({ left: 12, right: 10, top: 6, bottom: 6 })
        .borderRadius(14)
        .backgroundColor(themeStore.p.dangerBackground)
      } else if (this.voiceError.length > 0) {
        Row({ space: 6 }) {
          Text(this.voiceError)
            .fontSize(11)
            .fontColor(themeStore.p.danger)
            .maxLines(2)
            .layoutWeight(1)
          Text("✕")
            .fontSize(12)
            .fontColor(themeStore.p.muted)
            .padding({ left: 6, right: 4 })
            .onClick(() => {
              this.voiceError = "";
            })
        }
        .width("100%")
        .padding({ left: 10, right: 8, top: 4, bottom: 4 })
        .borderRadius(12)
        .backgroundColor(themeStore.p.dangerBackground)
      }

      if (this.editingQueuedRun !== null) {
        Row({ space: 8 }) {
          Text(tr("✎ Editing queued message", "✎ 正在编辑排队消息"))
            .fontSize(12)
            .fontWeight(FontWeight.Medium)
            .fontColor(themeStore.p.primary)
            .layoutWeight(1)
          Button(tr("Cancel", "取消"))
            .fontSize(11)
            .height(24)
            .padding({ left: 8, right: 8, top: 0, bottom: 0 })
            .borderRadius(10)
            .backgroundColor(themeStore.p.cardAlt)
            .fontColor(themeStore.p.muted)
            .onClick(() => {
              this.onCancelQueuedEdit();
            })
        }
        .width("100%")
        .padding({ left: 12, right: 10, top: 6, bottom: 6 })
        .borderRadius(14)
        .backgroundColor(`${themeStore.p.primary}1A`)
      }

      Column({ space: 6 }) {
        TextArea({ placeholder: this.inputPlaceholder(), text: this.draft })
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
            this.updateDraft(value);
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
          .constraintSize({ maxWidth: 165 })
          .onClick(() => {
            this.onOpenModelPicker();
          })

          // Plan / Build toggle chip
          Button(this.interactionMode === "plan" ? tr("Plan", "计划") : tr("Build", "执行"))
            .fontSize(12)
            .fontWeight(FontWeight.Medium)
            .height(30)
            .padding({ left: 9, right: 9, top: 0, bottom: 0 })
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

          // Runtime mode indicator chip (or live Queue / Steer switcher while agent is running)
          if (this.isRunning && this.editingQueuedRun === null) {
            Button(
              preferencesStore.followUpBehavior === "steer"
                ? tr("Steer", "实时引导")
                : tr("Queue", "排队发送"),
            )
              .fontSize(11)
              .fontWeight(FontWeight.Medium)
              .height(30)
              .padding({ left: 8, right: 8, top: 0, bottom: 0 })
              .borderRadius(15)
              .backgroundColor(`${themeStore.p.working}22`)
              .fontColor(themeStore.p.working)
              .onClick(() => {
                preferencesStore.followUpBehavior =
                  preferencesStore.followUpBehavior === "steer" ? "queue" : "steer";
                preferencesStore.persist();
              })
          } else {
            Button(shortRuntimeLabel(this.runtimeMode))
              .fontSize(11)
              .height(30)
              .padding({ left: 8, right: 8, top: 0, bottom: 0 })
              .borderRadius(15)
              .backgroundColor(themeStore.p.cardAlt)
              .fontColor(themeStore.p.muted)
              .onClick(() => {
                this.onOpenModelPicker();
              })
          }

          Blank()

          // Native HarmonyOS Voice Input (CoreSpeechKit) button
          Button(this.listening ? "●" : "🎙")
            .fontSize(this.listening ? 12 : 14)
            .width(34)
            .height(34)
            .padding(0)
            .borderRadius(17)
            .backgroundColor(this.listening ? themeStore.p.danger : themeStore.p.cardAlt)
            .fontColor(this.listening ? "#ffffff" : themeStore.p.foreground)
            .onClick(() => {
              this.toggleVoice();
            })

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

          // Send (or Save queued edit) button
          if (!this.isRunning || this.hasDraft() || this.editingQueuedRun !== null) {
            Button(this.editingQueuedRun !== null ? "✓" : "↑")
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
      .border({
        width: 1,
        color: this.listening ? themeStore.p.danger : themeStore.p.composerBorder,
      })
    }
    .width("100%")
    .padding({ left: 12, right: 12, top: 6, bottom: 10 + breakpointStore.inputBottomInsetVp })
    .backgroundColor(themeStore.p.screen)
  }
}
