/**
 * Official T3 Code floating Composer (`apps/mobile-nitro/src/features/thread/Composer.tsx` parity):
 *  - Elevated floating rounded-22 surface with subtle shadow, hairline border & soft focus ring
 *  - Single permanently-mounted `TextArea` instance: tapping, focusing, typing, blurring, or
 *    switching modes NEVER unmounts/remounts the input — zero flash, zero focus loss, zero keyboard bounce
 *  - Native HarmonyOS image & file attachments (`PhotoViewPicker` + `DocumentViewPicker`),
 *    inline thumbnail/file preview strip, HEIC/oversized auto-conversion, and per-thread retention
 *  - Scrollable left chip rail (`+`, Model+Effort, Plan/Build, Steer/Queue/Permissions) + pinned
 *    right controls (CoreSpeechKit Mic, Stop, Send/Spinner) so narrow phones never clip
 *  - Crisp Tabler vector icons (`T3Icon`) and real native HarmonyOS haptics (`hapticsManager`)
 */

import {
  attachmentPicker,
  composerDraftStore,
  formatAttachmentFileSize,
  hapticsManager,
  localizeEffortChoice,
  preferencesStore,
  themeStore,
  tr,
  voiceInputManager,
  type DraftAttachmentItem,
  type QueuedRunView,
} from "t3runtime";
import { breakpointStore, T3Icon } from "uikit";

const MAX_DRAFT_ATTACHMENTS: number = 20;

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
  @Param uploading: boolean = false;
  @Param modelLabel: string = "";
  @Param effortLabel: string = "";
  @Param interactionMode: string = "default";
  @Param runtimeMode: string = "full-access";
  @Param editingQueuedRun: QueuedRunView | null = null;
  @Event onSend: (text: string) => void = (): void => {};
  @Event onSendWithAttachments: (text: string, attachments: DraftAttachmentItem[]) => Promise<string> =
    (): Promise<string> => Promise.resolve("");
  @Event onStop: () => void = (): void => {};
  @Event onOpenModelPicker: () => void = (): void => {};
  @Event onTogglePlanMode: () => void = (): void => {};
  @Event onSaveQueuedEdit: (runId: string, text: string) => void = (): void => {};
  @Event onCancelQueuedEdit: () => void = (): void => {};

  @Local draft: string = "";
  @Local attachments: DraftAttachmentItem[] = [];
  @Local showAttachMenu: boolean = false;
  @Local pickingAttachments: boolean = false;
  @Local sendingAttachments: boolean = false;
  @Local attachError: string = "";
  @Local listening: boolean = false;
  @Local voiceError: string = "";
  @Local focused: boolean = false;
  @Local waveTick: number = 0;

  private attachmentsByThread: Map<string, DraftAttachmentItem[]> = new Map<string, DraftAttachmentItem[]>();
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
      this.saveAttachmentsForThread(this.syncedThreadId, this.attachments);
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

  private saveAttachmentsForThread(tid: string, list: DraftAttachmentItem[]): void {
    if (tid.length === 0) {
      return;
    }
    if (list.length === 0) {
      this.attachmentsByThread.delete(tid);
    } else {
      this.attachmentsByThread.set(tid, list.slice());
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
      this.saveAttachmentsForThread(this.syncedThreadId, this.attachments);
    }
    this.activeEditRunId = "";
    this.stashedDraftBeforeEdit = "";
    this.voiceError = "";
    this.attachError = "";
    this.showAttachMenu = false;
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
      this.showAttachMenu = false;
    } else if (this.activeEditRunId.length > 0) {
      this.activeEditRunId = "";
      this.draft = this.stashedDraftBeforeEdit;
      this.stashedDraftBeforeEdit = "";
    }
  }

  private loadDraftForThread(tid: string): void {
    this.syncedThreadId = tid;
    this.draft = tid.length > 0 ? composerDraftStore.getDraft(tid) : "";
    const saved = tid.length > 0 ? this.attachmentsByThread.get(tid) : undefined;
    this.attachments = saved !== undefined ? saved.slice() : [];
  }

  private updateDraft(next: string): void {
    this.draft = next;
    if (this.threadId.length > 0 && this.activeEditRunId.length === 0) {
      composerDraftStore.setDraft(this.threadId, next);
    }
  }

  private setThreadAttachments(next: DraftAttachmentItem[]): void {
    this.attachments = next;
    this.saveAttachmentsForThread(this.syncedThreadId, next);
  }

  private removeAttachment(id: string): void {
    hapticsManager.tap();
    const next: DraftAttachmentItem[] = [];
    for (let i = 0; i < this.attachments.length; i++) {
      const item = this.attachments[i];
      if (item.id === id) {
        attachmentPicker.discardFile(item.localPath);
      } else {
        next.push(item);
      }
    }
    this.setThreadAttachments(next);
    if (next.length === 0 && this.attachError.length > 0) {
      this.attachError = "";
    }
  }

  private async pickImages(): Promise<void> {
    this.showAttachMenu = false;
    const remaining = MAX_DRAFT_ATTACHMENTS - this.attachments.length;
    if (remaining <= 0) {
      hapticsManager.warning();
      this.attachError = tr(
        `Up to ${MAX_DRAFT_ATTACHMENTS} attachments per message.`,
        `每条消息最多添加 ${MAX_DRAFT_ATTACHMENTS} 个附件`,
      );
      return;
    }
    this.attachError = "";
    this.pickingAttachments = true;
    try {
      const picked = await attachmentPicker.pickImages(
        remaining,
        preferencesStore.resizeImageAttachments,
      );
      if (picked.length > 0) {
        hapticsManager.selection();
        this.setThreadAttachments(this.attachments.concat(picked));
      }
    } catch (err) {
      hapticsManager.error();
      this.attachError = err instanceof Error ? err.message : String(err);
    } finally {
      this.pickingAttachments = false;
    }
  }

  private async pickFiles(): Promise<void> {
    this.showAttachMenu = false;
    const remaining = MAX_DRAFT_ATTACHMENTS - this.attachments.length;
    if (remaining <= 0) {
      hapticsManager.warning();
      this.attachError = tr(
        `Up to ${MAX_DRAFT_ATTACHMENTS} attachments per message.`,
        `每条消息最多添加 ${MAX_DRAFT_ATTACHMENTS} 个附件`,
      );
      return;
    }
    this.attachError = "";
    this.pickingAttachments = true;
    try {
      const picked = await attachmentPicker.pickFiles(
        remaining,
        preferencesStore.resizeImageAttachments,
      );
      if (picked.length > 0) {
        hapticsManager.selection();
        this.setThreadAttachments(this.attachments.concat(picked));
      }
    } catch (err) {
      hapticsManager.error();
      this.attachError = err instanceof Error ? err.message : String(err);
    } finally {
      this.pickingAttachments = false;
    }
  }

  private isBusyUploading(): boolean {
    return this.uploading || this.sendingAttachments;
  }

  private canSubmit(): boolean {
    if (this.isBusyUploading()) {
      return false;
    }
    if (this.editingQueuedRun !== null) {
      return this.draft.trim().length > 0;
    }
    return this.draft.trim().length > 0 || this.attachments.length > 0;
  }

  private submit(): void {
    if (this.isBusyUploading()) {
      return;
    }
    if (this.listening) {
      this.stopWaveTimer();
      void voiceInputManager.stop();
      this.listening = false;
    }
    const text = this.draft.trim();
    if (this.editingQueuedRun !== null) {
      if (text.length === 0) {
        return;
      }
      hapticsManager.impact();
      const runId = this.editingQueuedRun.runId;
      this.activeEditRunId = "";
      this.draft = this.stashedDraftBeforeEdit;
      this.stashedDraftBeforeEdit = "";
      this.voiceError = "";
      this.onSaveQueuedEdit(runId, text);
      return;
    }
    if (text.length === 0 && this.attachments.length === 0) {
      return;
    }
    hapticsManager.impact();
    this.voiceError = "";
    this.attachError = "";
    if (this.attachments.length === 0) {
      this.onSend(text);
      this.updateDraft("");
      return;
    }
    const toSend = this.attachments.slice();
    const textToSend = text;
    this.sendingAttachments = true;
    this.onSendWithAttachments(textToSend, toSend)
      .then((errMsg: string) => {
        if (errMsg.length === 0) {
          this.updateDraft("");
          this.setThreadAttachments([]);
        } else {
          hapticsManager.error();
          this.attachError = errMsg;
        }
      })
      .catch((err: Error) => {
        hapticsManager.error();
        this.attachError = err instanceof Error ? err.message : String(err);
      })
      .finally(() => {
        this.sendingAttachments = false;
      });
  }

  private inputPlaceholder(): string {
    if (this.editingQueuedRun !== null) {
      return tr("Edit queued message…", "编辑排队消息内容…");
    }
    if (this.attachments.length > 0) {
      return tr("Add a message or tap send…", "补充说明，或直接发送附件…");
    }
    if (this.isRunning) {
      return preferencesStore.followUpBehavior === "steer"
        ? tr("Steer the running agent…", "实时引导当前智能体…")
        : tr("Queue a follow-up…", "排队发送追问…");
    }
    return tr("Ask anything…", "输入消息…");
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

  private barHeight(index: number): number {
    const phase = this.waveTick * 0.9 + index * 0.85;
    return Math.round(5 + Math.abs(Math.sin(phase)) * 12);
  }

  private composerBorderColor(): string {
    if (this.listening) {
      return themeStore.p.danger;
    }
    if (this.focused) {
      return themeStore.p.border;
    }
    return themeStore.p.composerBorder;
  }

  @Builder
  attachMenu() {
    Column({ space: 2 }) {
      Row({ space: 10 }) {
        T3Icon({ name: "photo", iconSize: 18, color: themeStore.p.foreground })
        Text(tr("Photos", "选择图片"))
          .fontSize(14)
          .fontColor(themeStore.p.foreground)
      }
      .width(164)
      .height(42)
      .padding({ left: 12, right: 12 })
      .borderRadius(10)
      .alignItems(VerticalAlign.Center)
      .onClick(() => {
        void this.pickImages();
      })

      Row({ space: 10 }) {
        T3Icon({ name: "paperclip", iconSize: 18, color: themeStore.p.foreground })
        Text(tr("Files", "选择文件"))
          .fontSize(14)
          .fontColor(themeStore.p.foreground)
      }
      .width(164)
      .height(42)
      .padding({ left: 12, right: 12 })
      .borderRadius(10)
      .alignItems(VerticalAlign.Center)
      .onClick(() => {
        void this.pickFiles();
      })
    }
    .padding(6)
    .backgroundColor(themeStore.p.groupedCard)
  }

  @Builder
  attachmentStrip() {
    Scroll() {
      Row({ space: 8 }) {
        ForEach(
          this.attachments,
          (att: DraftAttachmentItem) => {
            Stack({ alignContent: Alignment.TopEnd }) {
              if (att.kind === "image") {
                Image(att.localUri)
                  .width(64)
                  .height(64)
                  .borderRadius(14)
                  .objectFit(ImageFit.Cover)
                  .backgroundColor(themeStore.p.cardAlt)
                  .border({ width: 1, color: themeStore.p.borderSubtle })
              } else {
                Row({ space: 8 }) {
                  Row() {
                    T3Icon({ name: "file_text", iconSize: 18, color: themeStore.p.secondary })
                  }
                  .width(32)
                  .height(32)
                  .borderRadius(9)
                  .backgroundColor(themeStore.p.groupedCard)
                  .justifyContent(FlexAlign.Center)
                  .alignItems(VerticalAlign.Center)

                  Column({ space: 2 }) {
                    Text(att.name)
                      .fontSize(12)
                      .fontWeight(FontWeight.Medium)
                      .fontColor(themeStore.p.foreground)
                      .maxLines(1)
                      .textOverflow({ overflow: TextOverflow.Ellipsis })
                    Text(formatAttachmentFileSize(att.sizeBytes))
                      .fontSize(10)
                      .fontColor(themeStore.p.muted)
                      .maxLines(1)
                  }
                  .alignItems(HorizontalAlign.Start)
                  .constraintSize({ maxWidth: 128 })
                }
                .height(64)
                .padding({ left: 10, right: 18 })
                .borderRadius(14)
                .backgroundColor(themeStore.p.cardAlt)
                .border({ width: 1, color: themeStore.p.borderSubtle })
                .alignItems(VerticalAlign.Center)
              }

              // Remove corner badge
              Row() {
                T3Icon({ name: "x", iconSize: 11, color: "#FFFFFF" })
              }
              .width(20)
              .height(20)
              .margin({ top: 4, right: 4 })
              .borderRadius(10)
              .backgroundColor("#B8000000")
              .justifyContent(FlexAlign.Center)
              .alignItems(VerticalAlign.Center)
              .onClick(() => {
                if (!this.isBusyUploading()) {
                  this.removeAttachment(att.id);
                }
              })
            }
          },
          (att: DraftAttachmentItem) => att.id,
        )
      }
      .padding({ left: 10, right: 10, top: 8, bottom: 2 })
    }
    .scrollable(ScrollDirection.Horizontal)
    .scrollBar(BarState.Off)
    .width("100%")
  }

  @Builder
  sendOrStopControls() {
    Row({ space: 5 }) {
      // Native HarmonyOS Voice Input (CoreSpeechKit) button
      Row() {
        T3Icon({
          name: this.listening ? "stop_filled" : "mic",
          iconSize: this.listening ? 12 : 17,
          color: this.listening ? "#ffffff" : themeStore.p.foreground,
        })
      }
      .width(32)
      .height(32)
      .borderRadius(16)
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
            iconSize: 12,
            color: themeStore.p.danger,
          })
        }
        .width(32)
        .height(32)
        .borderRadius(16)
        .justifyContent(FlexAlign.Center)
        .alignItems(VerticalAlign.Center)
        .backgroundColor(themeStore.p.dangerBackground)
        .onClick(() => {
          hapticsManager.impact();
          this.onStop();
        })
      }

      // Send (or Upload spinner / Save queued edit) circular primary button
      if (!this.isRunning || this.canSubmit() || this.isBusyUploading() || this.editingQueuedRun !== null) {
        Row() {
          if (this.isBusyUploading()) {
            LoadingProgress()
              .width(16)
              .height(16)
              .color(themeStore.p.primaryForeground)
          } else {
            T3Icon({
              name: this.editingQueuedRun !== null ? "check" : "arrow_up",
              iconSize: 17,
              color: this.canSubmit() ? themeStore.p.primaryForeground : themeStore.p.tertiary,
            })
          }
        }
        .width(32)
        .height(32)
        .borderRadius(16)
        .justifyContent(FlexAlign.Center)
        .alignItems(VerticalAlign.Center)
        .backgroundColor(
          this.canSubmit() || this.isBusyUploading()
            ? themeStore.p.primary
            : themeStore.p.composerSendDisabled,
        )
        .enabled(this.canSubmit())
        .onClick(() => {
          this.submit();
        })
      }
    }
    .alignItems(VerticalAlign.Center)
  }

  build() {
    Column({ space: 6 }) {
      // ---- Floating Voice Recording / Error / Upload notice ----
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
      } else if (this.isBusyUploading()) {
        Row({ space: 8 }) {
          LoadingProgress()
            .width(14)
            .height(14)
            .color(themeStore.p.working)
          Text(tr("Uploading attachments…", "正在上传附件…"))
            .fontSize(11)
            .fontColor(themeStore.p.secondary)
            .layoutWeight(1)
        }
        .width("100%")
        .padding({ left: 12, right: 12, top: 6, bottom: 6 })
        .borderRadius(14)
        .backgroundColor(themeStore.p.groupedCard)
        .border({ width: 1, color: themeStore.p.borderSubtle })
      } else if (this.attachError.length > 0 || this.voiceError.length > 0) {
        Row({ space: 6 }) {
          T3Icon({ name: "alert_circle", iconSize: 14, color: themeStore.p.danger })
          Text(this.attachError.length > 0 ? this.attachError : this.voiceError)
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
            this.attachError = "";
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

      // ---- Single stable elevated rounded-22 Composer (ZERO TextArea remount on focus/blur!) ----
      Column({ space: 4 }) {
        if (this.attachments.length > 0 && this.editingQueuedRun === null) {
          this.attachmentStrip()
        }

        TextArea({ placeholder: this.inputPlaceholder(), text: this.draft })
          .width("100%")
          .constraintSize({ minHeight: 38, maxHeight: 132 })
          .fontSize(themeStore.bodyFontSize)
          .lineHeight(themeStore.bodyFontSize + 6)
          .backgroundColor(Color.Transparent)
          .fontColor(themeStore.p.foreground)
          .placeholderColor(themeStore.p.placeholder)
          .enterKeyType(
            preferencesStore.composerEnterBehavior === "send" ? EnterKeyType.Send : EnterKeyType.NEW_LINE,
          )
          .padding({ left: 10, right: 10, top: 8, bottom: 2 })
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
          // Attach image / file (+) button
          if (this.editingQueuedRun === null) {
            Row() {
              if (this.pickingAttachments) {
                LoadingProgress()
                  .width(14)
                  .height(14)
                  .color(themeStore.p.foreground)
              } else {
                T3Icon({ name: "plus", iconSize: 16, color: themeStore.p.foreground })
              }
            }
            .width(30)
            .height(30)
            .borderRadius(15)
            .backgroundColor(themeStore.p.cardAlt)
            .justifyContent(FlexAlign.Center)
            .alignItems(VerticalAlign.Center)
            .enabled(!this.pickingAttachments && !this.isBusyUploading())
            .bindMenu(this.showAttachMenu, this.attachMenu(), {
              onDisappear: () => {
                this.showAttachMenu = false;
              },
            })
            .onClick(() => {
              hapticsManager.selection();
              this.showAttachMenu = true;
            })
          }

          // Horizontally scrollable option chips so narrow phones never clip or overlap
          Scroll() {
            Row({ space: 6 }) {
              // Model & Effort Picker chip
              Row({ space: 4 }) {
                Text(this.modelChipText())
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
              .constraintSize({ maxWidth: 184 })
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
            }
          }
          .scrollable(ScrollDirection.Horizontal)
          .scrollBar(BarState.Off)
          .align(Alignment.Start)
          .layoutWeight(1)

          this.sendOrStopControls()
        }
        .width("100%")
        .padding({ left: 8, right: 8, bottom: 7 })
        .alignItems(VerticalAlign.Center)
      }
      .width("100%")
      .borderRadius(22)
      .backgroundColor(themeStore.p.composerSurface)
      .border({
        width: 1,
        color: this.composerBorderColor(),
      })
      .shadow({ radius: 20, color: "#28000000", offsetX: 0, offsetY: 6 })
    }
    .width("100%")
    .padding({ left: 12, right: 12, top: 4, bottom: 8 + breakpointStore.inputBottomInsetVp })
    .backgroundColor(Color.Transparent)
  }
}
