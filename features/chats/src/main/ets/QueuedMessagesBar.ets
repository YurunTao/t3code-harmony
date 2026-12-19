/**
 * Official-parity Queued Messages tray (`apps/mobile-nitro/src/features/thread/QueueSheet.tsx` &
 * `QueuedPill`): sits directly above `Composer` whenever server-side `queuedRuns` exist.
 *
 * Features:
 *  - Collapsible header showing live count (`排队消息 (N)` / `队列已暂停 (N)`) & Resume CTA when held
 *  - Scrollable list of queued messages with sequence numbers, attachment indicators, and "Editing" badge
 *  - Full server-backed controls on every queued message:
 *      - Send Now (`立即发送`: steers active turn or starts immediately if idle)
 *      - Edit (`编辑`: opens in Composer with live save/cancel banner)
 *      - Reorder (`↑` / `↓` when 2+ items are queued)
 *      - Remove (`移除`: cancels queued run on server)
 */

import {
  activeLanguage,
  hapticsManager,
  themeStore,
  tr,
  type QueuedRunView,
} from "t3runtime";
import { T3Icon } from "uikit";

@ComponentV2
export struct QueuedMessagesBar {
  @Param queuedRuns: QueuedRunView[] = [];
  @Param queueHeld: boolean = false;
  @Param canSendNow: boolean = false;
  @Param canPromoteToSteer: boolean = false;
  @Param busyRunId: string = "";
  @Param editingRunId: string = "";
  @Event onSendNow: (runId: string) => void = (): void => {};
  @Event onResumeQueue: () => void = (): void => {};
  @Event onEdit: (item: QueuedRunView) => void = (): void => {};
  @Event onReorder: (runId: string, beforeRunId: string | null) => void = (): void => {};
  @Event onRemove: (runId: string) => void = (): void => {};

  @Local expanded: boolean = true;

  private displayText(item: QueuedRunView): string {
    const trimmed = item.text.trim();
    if (trimmed.length > 0) {
      return trimmed;
    }
    if (item.attachmentCount > 0) {
      return tr(`Attachments (${item.attachmentCount})`, `附件 (${item.attachmentCount})`);
    }
    return tr("Queued message", "排队消息");
  }

  private canPromoteOrStart(item: QueuedRunView): boolean {
    if (this.busyRunId.length > 0 || this.editingRunId === item.runId) {
      return false;
    }
    if (this.canSendNow) {
      return true;
    }
    return this.canPromoteToSteer && !item.startsOwnTurn;
  }

  private headerLabel(): string {
    const count = this.queuedRuns.length;
    if (this.queueHeld) {
      return tr(`Queue paused (${count})`, `队列已暂停 (${count})`);
    }
    return tr(`Queued (${count})`, `排队中 (${count})`);
  }

  private moveUpBeforeId(index: number): string | null {
    if (index <= 0 || index >= this.queuedRuns.length) {
      return null;
    }
    return this.queuedRuns[index - 1].runId;
  }

  private moveDownBeforeId(index: number): string | null {
    // Reorder inserts `runId` BEFORE `beforeRunId` (or at end when `null`).
    if (index + 2 < this.queuedRuns.length) {
      return this.queuedRuns[index + 2].runId;
    }
    return null;
  }

  build() {
    if (this.queuedRuns.length > 0) {
      Column() {
        Column({ space: 6 }) {
        // Header pill / toggle bar
        Row({ space: 8 }) {
          Column()
            .width(7)
            .height(7)
            .borderRadius(4)
            .backgroundColor(this.queueHeld ? themeStore.p.warningForeground : themeStore.p.working)

          Text(this.headerLabel())
            .fontSize(12)
            .fontWeight(FontWeight.Bold)
            .fontColor(this.queueHeld ? themeStore.p.warningForeground : themeStore.p.foreground)

          if (!this.expanded && this.queuedRuns.length > 0) {
            Text(this.displayText(this.queuedRuns[0]))
              .fontSize(12)
              .fontColor(themeStore.p.muted)
              .maxLines(1)
              .textOverflow({ overflow: TextOverflow.Ellipsis })
              .layoutWeight(1)
          } else {
            Blank()
          }

          if (this.queueHeld) {
            Button(this.busyRunId === "__resume__" ? "…" : tr("Resume", "继续队列"))
              .fontSize(11)
              .fontWeight(FontWeight.Medium)
              .height(24)
              .padding({ left: 10, right: 10, top: 0, bottom: 0 })
              .borderRadius(12)
              .backgroundColor(themeStore.p.primary)
              .fontColor(themeStore.p.primaryForeground)
              .enabled(this.busyRunId.length === 0)
              .onClick(() => {
                hapticsManager.impact();
                this.onResumeQueue();
              })
          }

          T3Icon({
            name: this.expanded ? "chevron_down" : "chevron_right",
            iconSize: 13,
            color: themeStore.p.tertiary,
          })
        }
        .width("100%")
        .alignItems(VerticalAlign.Center)
        .padding({ left: 12, right: 10, top: 8, bottom: this.expanded ? 4 : 8 })
        .onClick(() => {
          hapticsManager.tap();
          this.expanded = !this.expanded;
        })

        if (this.expanded) {
          Scroll() {
            Column({ space: 6 }) {
              ForEach(
                this.queuedRuns,
                (item: QueuedRunView, index: number) => {
                  Column({ space: 6 }) {
                    Row({ space: 8 }) {
                      Text(`${index + 1}`)
                        .fontSize(10)
                        .fontWeight(FontWeight.Bold)
                        .fontColor(
                          this.editingRunId === item.runId ? themeStore.p.primaryForeground : themeStore.p.muted,
                        )
                        .width(18)
                        .height(18)
                        .borderRadius(9)
                        .textAlign(TextAlign.Center)
                        .backgroundColor(
                          this.editingRunId === item.runId ? themeStore.p.primary : themeStore.p.cardAlt,
                        )

                      Text(this.displayText(item))
                        .fontSize(13)
                        .lineHeight(18)
                        .fontColor(
                          this.editingRunId === item.runId ? themeStore.p.muted : themeStore.p.foreground,
                        )
                        .maxLines(2)
                        .textOverflow({ overflow: TextOverflow.Ellipsis })
                        .layoutWeight(1)

                      if (item.attachmentCount > 0) {
                        Row({ space: 2 }) {
                          T3Icon({ name: "paperclip", iconSize: 12, color: themeStore.p.muted })
                          Text(`${item.attachmentCount}`)
                            .fontSize(11)
                            .fontColor(themeStore.p.muted)
                        }
                      }

                      if (this.editingRunId === item.runId) {
                        Text(tr("Editing", "编辑中"))
                          .fontSize(10)
                          .fontWeight(FontWeight.Bold)
                          .fontColor(themeStore.p.primary)
                          .padding({ left: 6, right: 6, top: 2, bottom: 2 })
                          .borderRadius(6)
                          .backgroundColor(`${themeStore.p.primary}1F`)
                      }
                    }
                    .width("100%")
                    .alignItems(VerticalAlign.Top)
                    .onClick(() => {
                      if (this.busyRunId.length === 0 && this.editingRunId !== item.runId) {
                        this.onEdit(item);
                      }
                    })

                    // Action strip: Send Now / Edit / Reorder / Remove
                    Row({ space: 6 }) {
                      if (this.canSendNow || this.canPromoteToSteer) {
                        Button(
                          this.busyRunId === item.runId
                            ? "…"
                            : this.canSendNow
                              ? tr("Send now", "立即发送")
                              : tr("Steer now", "插队发送"),
                        )
                          .fontSize(11)
                          .fontWeight(FontWeight.Medium)
                          .height(25)
                          .padding({ left: 10, right: 10, top: 0, bottom: 0 })
                          .borderRadius(10)
                          .backgroundColor(themeStore.p.primary)
                          .fontColor(themeStore.p.primaryForeground)
                          .enabled(this.canPromoteOrStart(item))
                          .opacity(this.canPromoteOrStart(item) ? 1 : 0.45)
                          .onClick(() => {
                            if (this.canPromoteOrStart(item)) {
                              hapticsManager.impact();
                              this.onSendNow(item.runId);
                            }
                          })
                      }

                      Button(tr("Edit", "编辑"))
                        .fontSize(11)
                        .height(25)
                        .padding({ left: 9, right: 9, top: 0, bottom: 0 })
                        .borderRadius(10)
                        .backgroundColor(themeStore.p.cardAlt)
                        .fontColor(themeStore.p.foreground)
                        .enabled(this.busyRunId.length === 0 && this.editingRunId !== item.runId)
                        .opacity(this.busyRunId.length === 0 && this.editingRunId !== item.runId ? 1 : 0.45)
                        .onClick(() => {
                          this.onEdit(item);
                        })

                      if (this.queuedRuns.length >= 2) {
                        Button("↑")
                          .fontSize(11)
                          .width(26)
                          .height(25)
                          .padding(0)
                          .borderRadius(10)
                          .backgroundColor(themeStore.p.cardAlt)
                          .fontColor(themeStore.p.foreground)
                          .enabled(this.busyRunId.length === 0 && index > 0)
                          .opacity(this.busyRunId.length === 0 && index > 0 ? 1 : 0.35)
                          .onClick(() => {
                            const before = this.moveUpBeforeId(index);
                            if (before !== null) {
                              this.onReorder(item.runId, before);
                            }
                          })

                        Button("↓")
                          .fontSize(11)
                          .width(26)
                          .height(25)
                          .padding(0)
                          .borderRadius(10)
                          .backgroundColor(themeStore.p.cardAlt)
                          .fontColor(themeStore.p.foreground)
                          .enabled(this.busyRunId.length === 0 && index < this.queuedRuns.length - 1)
                          .opacity(this.busyRunId.length === 0 && index < this.queuedRuns.length - 1 ? 1 : 0.35)
                          .onClick(() => {
                            this.onReorder(item.runId, this.moveDownBeforeId(index));
                          })
                      }

                      Blank()

                      Button(tr("Remove", "移除"))
                        .fontSize(11)
                        .height(25)
                        .padding({ left: 9, right: 9, top: 0, bottom: 0 })
                        .borderRadius(10)
                        .backgroundColor(themeStore.p.dangerBackground)
                        .fontColor(themeStore.p.danger)
                        .enabled(this.busyRunId.length === 0)
                        .opacity(this.busyRunId.length === 0 ? 1 : 0.45)
                        .onClick(() => {
                          hapticsManager.warning();
                          this.onRemove(item.runId);
                        })
                    }
                    .width("100%")
                    .alignItems(VerticalAlign.Center)
                  }
                  .width("100%")
                  .padding({ left: 10, right: 10, top: 8, bottom: 8 })
                  .borderRadius(12)
                  .backgroundColor(themeStore.p.screen)
                  .border({
                    width: 1,
                    color: this.editingRunId === item.runId ? themeStore.p.primary : themeStore.p.borderSubtle,
                  })
                },
                (item: QueuedRunView, index: number) =>
                  `${item.runId}-${index}-${item.text.length}-${item.attachmentCount}-${this.busyRunId === item.runId ? 1 : 0}-${this.editingRunId === item.runId ? 1 : 0}-${this.canSendNow ? 1 : 0}-${this.canPromoteToSteer ? 1 : 0}-${activeLanguage()}`,
              )
            }
            .width("100%")
            .padding({ left: 8, right: 8, bottom: 8 })
          }
          .constraintSize({ maxHeight: 196 })
          .scrollBar(BarState.Auto)
          .width("100%")
        }
      }
        .width("100%")
        .backgroundColor(themeStore.p.groupedCard)
        .borderRadius(18)
        .shadow({ radius: 14, color: "#22000000", offsetX: 0, offsetY: 4 })
        .border({ width: 1, color: this.queueHeld ? themeStore.p.warningForeground : themeStore.p.border })
      }
      .width("100%")
      .padding({ left: 12, right: 12, top: 4, bottom: 2 })
      .transition(
        TransitionEffect.move(TransitionEdge.BOTTOM)
          .combine(TransitionEffect.OPACITY)
          .animation({ duration: 200, curve: Curve.FastOutSlowIn }),
      )
    }
  }
}
