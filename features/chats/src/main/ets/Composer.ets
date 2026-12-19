/**
 * Official T3 Code floating Composer (`apps/mobile-nitro/src/features/thread/Composer.tsx` parity):
 *  - Translucent/elevated floating capsule (`borderRadius: 26`, shadow + hairline border) hovering
 *    cleanly over the bottom of `ThreadTimeline`
 *  - Compact single-row resting pill (`[Input] [Model] [Mic] [↑]`) that expands smoothly when typing,
 *    running a turn, listening, or editing a queued message — showing Effort, Plan/Build, and
 *    Queue/Steer controls
 *  - Crisp Tabler vector icons (`T3Icon`) and real native HarmonyOS haptics (`hapticsManager`)
 *  - Per-thread persistent drafts (`composerDraftStore`) and CoreSpeechKit voice dictation
 */

import {
  composerDraftStore,
  hapticsManager,
  localizeEffortChoice,
  preferencesStore,
  themeStore,
  tr,
  voiceInputManager,
  type QueuedRunView,
} from "t3runtime";
import { breakpointStore, T3Icon } from "uikit";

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
  @Local focused: boolean = false;
  @Local waveTick: number = 0;

  private baseDraftBeforeVoice: string = "";
  private syncedThreadId: string = "";
  private activeEditRunId: string = "";
  private stashedDraftBeforeEdit: string = "";
  private waveTimerId: number = -1;

  aboutToAppear(): void {
    this.loadDraftForThread(this.threadId);
  }

  aboutToDisappear(): void {
    this.stopWaveTimer();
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

  private startWaveTimer(): void {
    if (this.waveTimerId === -1) {
      this.waveTimerId = setInterval(() => {
        this.waveTick = (this.waveTick + 1) % 1000;
      }, 180);
    }
  }

  private stopWaveTimer(): void {
    if (this.waveTimerId !== -1) {
      clearInterval(this.waveTimerId);
      this.waveTimerId = -1;
    }
  }

  @Monitor("threadId")
  onThreadChanged(): void {
    this.stopWaveTimer();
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
      this.stopWaveTimer();
      void voiceInputManager.stop();
      this.listening = false;
    }
    const text = this.draft.trim();
    if (text.length === 0) {
      return;
    }
    hapticsManager.impact();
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
        ? tr("Steer the running agent…", "实时引导当前智能体…")
        : tr("Queue a follow-up…", "排队发送追问…");
    }
    return tr("Ask anything", "输入消息…");
  }

  private toggleVoice(): void {
    hapticsManager.selection();
    if (this.listening) {
      this.listening = false;
      this.stopWaveTimer();
      void voiceInputManager.stop();
      return;
    }
    this.voiceError = "";
    this.baseDraftBeforeVoice = this.draft;
    this.startWaveTimer();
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
        if (!isListening) {
          this.stopWaveTimer();
        }
        if (err.length > 0) {
          hapticsManager.error();
          this.voiceError = err;
        }
      },
    );
  }

  private hasDraft(): boolean {
    return this.draft.trim().length > 0;
  }

  private isExpanded(): boolean {
    return (
      this.draft.length > 0 ||
      this.focused ||
      this.isRunning ||
      this.editingQueuedRun !== null ||
      this.listening ||
      this.interactionMode === "plan"
    );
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

  private modelChipText(compact: boolean): string {
    const base = this.modelLabel.length > 0 ? this.modelLabel : tr("Model", "模型");
    return compact ? base : `${base}${this.effortSuffix()}`;
  }

  private barHeight(index: number): number {
    const phase = (this.waveTick * 0.9 + index * 0.85);
    return Math.round(5 + Math.abs(Math.sin(phase)) * 12);
  }

  @Builder
  sendOrStopControls() {
    Row({ space: 6 }) {
      // Native HarmonyOS Voice Input (CoreSpeechKit) button
      Row() {
        T3Icon({
          name: this.listening ? "stop_filled" : "mic",
          iconSize: this.listening ? 12 : 18,
          color: this.listening ? "#ffffff" : themeStore.p.foreground,
        })
      }
      .width(34)
      .height(34)
      .borderRadius(17)
      .justifyContent(FlexAlign.Center)
      .alignItems(VerticalAlign.Center)
      .backgroundColor(this.listening ? themeStore.p.danger : Color.Transparent)
      .onClick(() => {
        this.toggleVoice();
      })

      // Stop button when running
      if (this.isRunning) {
        Row() {
          T3Icon({
            name: "stop_filled",
            iconSize: 13,
            color: themeStore.p.danger,
          })
        }
        .width(34)
        .height(34)
        .borderRadius(17)
        .justifyContent(FlexAlign.Center)
        .alignItems(VerticalAlign.Center)
        .backgroundColor(themeStore.p.dangerBackground)
        .onClick(() => {
          hapticsManager.impact();
          this.onStop();
        })
      }

      // Send (or Save queued edit) circular primary button
      if (!this.isRunning || this.hasDraft() || this.editingQueuedRun !== null) {
        Row() {
          T3Icon({
            name: this.editingQueuedRun !== null ? "check" : "arrow_up",
            iconSize: 17,
            color: this.hasDraft() ? themeStore.p.primaryForeground : themeStore.p.tertiary,
          })
        }
        .width(34)
        .height(34)
        .borderRadius(17)
        .justifyContent(FlexAlign.Center)
        .alignItems(VerticalAlign.Center)
        .backgroundColor(
          this.hasDraft() ? themeStore.p.primary : themeStore.p.composerSendDisabled,
        )
        .enabled(this.hasDraft())
        .onClick(() => {
          this.submit();
        })
      }
    }
    .alignItems(VerticalAlign.Center)
  }

  build() {
    Column({ space: 6 }) {
      // ---- Floating Voice Recording / Error notice ----
      if (this.listening) {
        Row({ space: 10 }) {
          Row({ space: 3 }) {
            ForEach([0, 1, 2, 3, 4], (idx: number) => {
              Column()
                .width(3)
                .height(this.barHeight(idx))
                .borderRadius(2)
                .backgroundColor(themeStore.p.danger)
                .animation({ duration: 160, curve: Curve.EaseInOut })
            }, (idx: number) => `w-${idx}`)
          }
          .height(20)
          .alignItems(VerticalAlign.Center)

          Text(tr("Listening… tap mic to stop", "正在聆听，说完后点停止…"))
            .fontSize(12)
            .fontWeight(FontWeight.Medium)
            .fontColor(themeStore.p.danger)
            .layoutWeight(1)

          Row() {
            Text(tr("Cancel", "取消"))
              .fontSize(11)
              .fontWeight(FontWeight.Medium)
              .fontColor(themeStore.p.muted)
          }
          .height(24)
          .padding({ left: 9, right: 9 })
          .borderRadius(12)
          .alignItems(VerticalAlign.Center)
          .backgroundColor(themeStore.p.cardAlt)
          .onClick(() => {
            hapticsManager.tap();
            this.listening = false;
            this.stopWaveTimer();
            void voiceInputManager.cancel();
            this.updateDraft(this.baseDraftBeforeVoice);
          })
        }
        .width("100%")
        .padding({ left: 12, right: 10, top: 7, bottom: 7 })
        .borderRadius(16)
        .backgroundColor(themeStore.p.groupedCard)
        .border({ width: 1, color: themeStore.p.danger })
        .shadow({ radius: 10, color: "#22000000", offsetX: 0, offsetY: 2 })
      } else if (this.voiceError.length > 0) {
        Row({ space: 6 }) {
          T3Icon({ name: "alert_circle", iconSize: 14, color: themeStore.p.danger })
          Text(this.voiceError)
            .fontSize(11)
            .fontColor(themeStore.p.danger)
            .maxLines(2)
            .layoutWeight(1)
          Row() {
            T3Icon({ name: "x", iconSize: 13, color: themeStore.p.muted })
          }
          .width(24)
          .height(24)
          .justifyContent(FlexAlign.Center)
          .alignItems(VerticalAlign.Center)
          .onClick(() => {
            hapticsManager.tap();
            this.voiceError = "";
          })
        }
        .width("100%")
        .padding({ left: 12, right: 8, top: 6, bottom: 6 })
        .borderRadius(14)
        .backgroundColor(themeStore.p.dangerBackground)
      }

      // ---- Inline Queued Message Edit banner ----
      if (this.editingQueuedRun !== null) {
        Row({ space: 8 }) {
          T3Icon({ name: "edit", iconSize: 13, color: themeStore.p.muted })
          Text(tr("Editing queued message", "正在编辑排队消息"))
            .fontSize(12)
            .fontWeight(FontWeight.Medium)
            .fontColor(themeStore.p.foreground)
            .layoutWeight(1)
          Row() {
            Text(tr("Cancel", "取消"))
              .fontSize(12)
              .fontWeight(FontWeight.Medium)
              .fontColor(themeStore.p.primary)
          }
          .height(26)
          .padding({ left: 8, right: 8 })
          .borderRadius(10)
          .alignItems(VerticalAlign.Center)
          .onClick(() => {
            hapticsManager.tap();
            this.onCancelQueuedEdit();
          })
        }
        .width("100%")
        .padding({ left: 14, right: 10, top: 4, bottom: 2 })
      }

      // ---- Official floating capsule / expanded rounded-22 Composer surface ----
      Column({ space: this.isExpanded() ? 6 : 0 }) {
        if (!this.isExpanded()) {
          // Single-row sleek pill (official apps/mobile-nitro resting state)
          Row({ space: 4 }) {
            TextArea({ placeholder: this.inputPlaceholder(), text: this.draft })
              .layoutWeight(1)
              .constraintSize({ minHeight: 38, maxHeight: 132 })
              .fontSize(themeStore.bodyFontSize)
              .lineHeight(themeStore.bodyFontSize + 5)
              .backgroundColor(Color.Transparent)
              .fontColor(themeStore.p.foreground)
              .placeholderColor(themeStore.p.placeholder)
              .enterKeyType(
                preferencesStore.composerEnterBehavior === "send" ? EnterKeyType.Send : EnterKeyType.NEW_LINE,
              )
              .padding({ left: 8, right: 4, top: 8, bottom: 8 })
              .onFocus(() => {
                this.focused = true;
              })
              .onBlur(() => {
                this.focused = false;
              })
              .onChange((value: string) => {
                this.updateDraft(value);
              })
              .onSubmit(() => {
                if (preferencesStore.composerEnterBehavior === "send") {
                  this.submit();
                }
              })

            Row({ space: 3 }) {
              Text(this.modelChipText(true))
                .fontSize(12)
                .fontWeight(FontWeight.Medium)
                .fontColor(themeStore.p.secondary)
                .maxLines(1)
                .textOverflow({ overflow: TextOverflow.Ellipsis })
              T3Icon({ name: "chevron_down", iconSize: 11, color: themeStore.p.muted })
            }
            .height(30)
            .padding({ left: 9, right: 7 })
            .borderRadius(15)
            .backgroundColor(themeStore.p.cardAlt)
            .constraintSize({ maxWidth: 116 })
            .alignItems(VerticalAlign.Center)
            .onClick(() => {
              hapticsManager.selection();
              this.onOpenModelPicker();
            })

            this.sendOrStopControls()
          }
          .width("100%")
          .alignItems(VerticalAlign.Center)
          .padding({ left: 6, right: 6, top: 4, bottom: 4 })
        } else {
          // Expanded multi-control Composer (official apps/mobile-nitro drafting/running state)
          TextArea({ placeholder: this.inputPlaceholder(), text: this.draft })
            .width("100%")
            .constraintSize({ minHeight: 40, maxHeight: 132 })
            .fontSize(themeStore.bodyFontSize)
            .lineHeight(themeStore.bodyFontSize + 6)
            .backgroundColor(Color.Transparent)
            .fontColor(themeStore.p.foreground)
            .placeholderColor(themeStore.p.placeholder)
            .enterKeyType(
              preferencesStore.composerEnterBehavior === "send" ? EnterKeyType.Send : EnterKeyType.NEW_LINE,
            )
            .padding({ left: 8, right: 8, top: 8, bottom: 2 })
            .onFocus(() => {
              this.focused = true;
            })
            .onBlur(() => {
              this.focused = false;
            })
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
            Row({ space: 4 }) {
              Text(this.modelChipText(false))
                .fontSize(12)
                .fontWeight(FontWeight.Medium)
                .fontColor(themeStore.p.secondary)
                .maxLines(1)
                .textOverflow({ overflow: TextOverflow.Ellipsis })
              T3Icon({ name: "chevron_down", iconSize: 11, color: themeStore.p.muted })
            }
            .height(30)
            .padding({ left: 10, right: 8 })
            .borderRadius(15)
            .backgroundColor(themeStore.p.cardAlt)
            .constraintSize({ maxWidth: 168 })
            .alignItems(VerticalAlign.Center)
            .onClick(() => {
              hapticsManager.selection();
              this.onOpenModelPicker();
            })

            // Plan / Build toggle chip
            Row() {
              Text(this.interactionMode === "plan" ? tr("Plan", "计划") : tr("Build", "执行"))
                .fontSize(12)
                .fontWeight(FontWeight.Medium)
                .fontColor(
                  this.interactionMode === "plan" ? themeStore.p.input : themeStore.p.secondary,
                )
            }
            .height(30)
            .padding({ left: 10, right: 10 })
            .borderRadius(15)
            .alignItems(VerticalAlign.Center)
            .backgroundColor(
              this.interactionMode === "plan" ? `${themeStore.p.input}26` : themeStore.p.cardAlt,
            )
            .onClick(() => {
              hapticsManager.selection();
              this.onTogglePlanMode();
            })

            // Runtime mode indicator chip (or live Queue / Steer switcher while agent is running)
            if (this.isRunning && this.editingQueuedRun === null) {
              Row() {
                Text(
                  preferencesStore.followUpBehavior === "steer"
                    ? tr("Steer", "实时引导")
                    : tr("Queue", "排队发送"),
                )
                  .fontSize(11)
                  .fontWeight(FontWeight.Medium)
                  .fontColor(themeStore.p.working)
              }
              .height(30)
              .padding({ left: 9, right: 9 })
              .borderRadius(15)
              .alignItems(VerticalAlign.Center)
              .backgroundColor(`${themeStore.p.working}22`)
              .onClick(() => {
                hapticsManager.selection();
                preferencesStore.followUpBehavior =
                  preferencesStore.followUpBehavior === "steer" ? "queue" : "steer";
                preferencesStore.persist();
              })
            } else {
              Row() {
                Text(shortRuntimeLabel(this.runtimeMode))
                  .fontSize(11)
                  .fontColor(themeStore.p.muted)
              }
              .height(30)
              .padding({ left: 9, right: 9 })
              .borderRadius(15)
              .alignItems(VerticalAlign.Center)
              .backgroundColor(themeStore.p.cardAlt)
              .onClick(() => {
                hapticsManager.selection();
                this.onOpenModelPicker();
              })
            }

            Blank()

            this.sendOrStopControls()
          }
          .width("100%")
          .padding({ left: 6, right: 6, bottom: 6 })
          .alignItems(VerticalAlign.Center)
        }
      }
      .width("100%")
      .borderRadius(this.isExpanded() ? 22 : 26)
      .backgroundColor(themeStore.p.composerSurface)
      .border({
        width: 1,
        color: this.listening ? themeStore.p.danger : themeStore.p.composerBorder,
      })
      .shadow({ radius: 20, color: "#28000000", offsetX: 0, offsetY: 6 })
      .animation({ duration: 180, curve: Curve.FastOutSlowIn })
    }
    .width("100%")
    .padding({ left: 12, right: 12, top: 4, bottom: 8 + breakpointStore.inputBottomInsetVp })
    .backgroundColor(Color.Transparent)
  }
}
