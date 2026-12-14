/**
 * Official T3 Code thread timeline (`apps/mobile-nitro/src/features/thread/Timeline.tsx` parity):
 *  - Right-aligned rounded-20 user bubbles with attachment chips, timestamp, and copy button
 *  - Full-width assistant Markdown prose with copy feedback & timestamp
 *  - Collapsible Thinking / Reasoning blocks ("Thought ▸" / "Thinking…")
 *  - Collapsible Tool Activity Groups ("Ran 3 commands ▸", "Edited 2 files ▸") with expandable tool details
 *  - Proposed Plan cards with 1-tap "Approve & Implement"
 *  - Pending Approval & User Input question cards
 *  - Auto-scroll to bottom + floating circular "↓" jump-to-bottom button
 */

import {
  preferencesStore,
  T3RuntimeClient,
  themeStore,
  type PendingRuntimeRequestView,
  type ThreadTimelineItem,
  type ToolCallDetailView,
  type ToolCategoryIcon,
  type ToolCallVisibilityPref,
} from "t3runtime";
import { MarkdownView } from "./MarkdownView.ets";
import { ApprovalCard } from "./ApprovalCard.ets";

function toolIconGlyph(icon: ToolCategoryIcon): string {
  if (icon === "command") {
    return "$";
  }
  if (icon === "edit") {
    return "✎";
  }
  if (icon === "read") {
    return "◎";
  }
  if (icon === "search") {
    return "⌕";
  }
  if (icon === "browser") {
    return "🌐";
  }
  if (icon === "agent") {
    return "◈";
  }
  return "⚙";
}

function toolStatusColor(status: string): string {
  if (status === "running") {
    return themeStore.p.working;
  }
  if (status === "failure") {
    return themeStore.p.danger;
  }
  if (status === "success") {
    return themeStore.p.done;
  }
  return themeStore.p.muted;
}

function timelineItemSame(a: ThreadTimelineItem, b: ThreadTimelineItem): boolean {
  return (
    a.id === b.id &&
    a.kind === b.kind &&
    a.text.length === b.text.length &&
    a.text === b.text &&
    a.toolCalls.length === b.toolCalls.length &&
    a.streaming === b.streaming &&
    a.toolStatus === b.toolStatus &&
    a.awaitingInput === b.awaitingInput
  );
}

/**
 * Virtualized `LazyForEach` data source for the thread timeline.
 * Performs targeted tail updates (`onDataChange` / `onDataAdd`) during live streaming so
 * off-screen messages stay unmounted and historical rows are never rebuilt.
 */
class TimelineDataSource implements IDataSource {
  private items: ThreadTimelineItem[] = [];
  private listeners: DataChangeListener[] = [];

  totalCount(): number {
    return this.items.length;
  }

  getData(index: number): ThreadTimelineItem {
    return this.items[index];
  }

  registerDataChangeListener(listener: DataChangeListener): void {
    if (this.listeners.indexOf(listener) < 0) {
      this.listeners.push(listener);
    }
  }

  unregisterDataChangeListener(listener: DataChangeListener): void {
    const idx = this.listeners.indexOf(listener);
    if (idx >= 0) {
      this.listeners.splice(idx, 1);
    }
  }

  update(next: ThreadTimelineItem[]): void {
    const prev = this.items;
    const prevLen = prev.length;
    const nextLen = next.length;

    // Fast-path 1: streaming delta mutating ONLY the last item in place.
    if (prevLen === nextLen && prevLen > 0) {
      let prefixEqual = true;
      for (let i = 0; i < prevLen - 1; i++) {
        if (!timelineItemSame(prev[i], next[i])) {
          prefixEqual = false;
          break;
        }
      }
      if (prefixEqual) {
        if (timelineItemSame(prev[prevLen - 1], next[nextLen - 1])) {
          return;
        }
        this.items = next;
        for (let l = 0; l < this.listeners.length; l++) {
          this.listeners[l].onDataChange(prevLen - 1);
        }
        return;
      }
    }

    // Fast-path 2: single item appended at the end.
    if (nextLen === prevLen + 1) {
      let prefixEqual = true;
      for (let i = 0; i < prevLen; i++) {
        if (!timelineItemSame(prev[i], next[i])) {
          prefixEqual = false;
          break;
        }
      }
      if (prefixEqual) {
        this.items = next;
        for (let l = 0; l < this.listeners.length; l++) {
          this.listeners[l].onDataAdd(prevLen);
        }
        return;
      }
    }

    this.items = next;
    for (let l = 0; l < this.listeners.length; l++) {
      this.listeners[l].onDataReloaded();
    }
  }
}

@ComponentV2
export struct ThreadTimeline {
  @Param threadId: string = "";
  @Param items: ThreadTimelineItem[] = [];
  @Param pendingRequests: PendingRuntimeRequestView[] = [];
  @Param isRunning: boolean = false;
  @Param activeToolLabel: string = "";
  @Param revision: number = 0;
  @Param toolCallVisibility: ToolCallVisibilityPref = "showAll";
  @Event onRespondApproval: (requestId: string, decision: string) => void = (): void => {};
  @Event onSubmitUserInput: (requestId: string, answers: Object) => void = (): void => {};
  @Event onApprovePlan: (planId: string) => void = (): void => {};

  private scroller: Scroller = new Scroller();
  private timelineSource: TimelineDataSource = new TimelineDataSource();
  @Local expandedIds: Record<string, boolean> = {};
  @Local copiedId: string = "";
  @Local atBottom: boolean = true;

  private lastThreadId: string = "";
  private lastItemCount: number = 0;
  private scrollTimerId: number = -1;
  private copyTimerId: number = -1;

  aboutToAppear(): void {
    this.lastThreadId = this.threadId;
    this.lastItemCount = this.items.length;
    this.timelineSource.update(this.computeVisibleItems());
  }

  aboutToDisappear(): void {
    if (this.scrollTimerId !== -1) {
      clearTimeout(this.scrollTimerId);
      this.scrollTimerId = -1;
    }
    if (this.copyTimerId !== -1) {
      clearTimeout(this.copyTimerId);
      this.copyTimerId = -1;
    }
  }

  private scheduleScrollToBottom(delayMs: number): void {
    if (this.scrollTimerId !== -1) {
      clearTimeout(this.scrollTimerId);
    }
    this.scrollTimerId = setTimeout(() => {
      this.scrollTimerId = -1;
      this.scrollToBottom();
    }, delayMs);
  }

  @Monitor("threadId", "revision", "items", "toolCallVisibility")
  onTimelineChange(): void {
    const switched = this.threadId !== this.lastThreadId;
    const grew = this.items.length > this.lastItemCount;
    this.lastThreadId = this.threadId;
    this.lastItemCount = this.items.length;
    this.timelineSource.update(this.computeVisibleItems());
    if (switched) {
      this.expandedIds = {};
      this.atBottom = true;
      this.scheduleScrollToBottom(60);
    } else if (this.atBottom && (grew || this.isRunning)) {
      this.scheduleScrollToBottom(30);
    }
  }

  private scrollToBottom(): void {
    try {
      this.scroller.scrollEdge(Edge.Bottom);
      this.atBottom = true;
    } catch {
      // scroller not attached yet
    }
  }

  private isExpanded(id: string): boolean {
    return this.expandedIds[id] === true;
  }

  private toggleExpanded(id: string): void {
    const next: Record<string, boolean> = {};
    const keys = Object.keys(this.expandedIds);
    for (let i = 0; i < keys.length; i++) {
      next[keys[i]] = this.expandedIds[keys[i]];
    }
    next[id] = !this.isExpanded(id);
    this.expandedIds = next;
  }

  private copyMessage(id: string, text: string): void {
    if (text.length === 0) {
      return;
    }
    T3RuntimeClient.shared().copyToClipboard(text).catch(() => undefined);
    this.copiedId = id;
    if (this.copyTimerId !== -1) {
      clearTimeout(this.copyTimerId);
    }
    this.copyTimerId = setTimeout(() => {
      this.copyTimerId = -1;
      if (this.copiedId === id) {
        this.copiedId = "";
      }
    }, 1300);
  }

  private computeVisibleItems(): ThreadTimelineItem[] {
    const mode = this.toolCallVisibility;
    if (mode === "showAll") {
      return this.items.slice();
    }
    const out: ThreadTimelineItem[] = [];
    for (let i = 0; i < this.items.length; i++) {
      const item = this.items[i];
      if (mode === "zen") {
        if (item.kind === "user" || item.kind === "assistant" || item.kind === "plan" || item.awaitingInput) {
          out.push(item);
        }
      } else if (mode === "hideAll") {
        if (item.kind !== "tool_group" && item.kind !== "tool") {
          out.push(item);
        } else if (item.awaitingInput || item.toolStatus === "failure") {
          out.push(item);
        }
      } else if (mode === "hideSuccessful") {
        if (item.kind === "tool_group" || item.kind === "tool") {
          if (item.toolStatus === "running" || item.toolStatus === "failure" || item.awaitingInput) {
            out.push(item);
          }
        } else {
          out.push(item);
        }
      }
    }
    return out;
  }

  private chatMaxWidth(): number {
    if (preferencesStore.chatWidth === "full") {
      return 2400;
    }
    if (preferencesStore.chatWidth === "wide") {
      return 980;
    }
    return 760;
  }

  build() {
    Column() {
      Stack({ alignContent: Alignment.BottomEnd }) {
        if (this.items.length === 0 && this.pendingRequests.length === 0) {
          Column({ space: 8 }) {
            Text(this.isRunning ? "Starting turn…" : "Start the conversation")
              .fontSize(16)
              .fontWeight(FontWeight.Medium)
              .fontColor(themeStore.p.muted)
            Text("Type a message below or tap the model chip to customize permissions.")
              .fontSize(13)
              .fontColor(themeStore.p.tertiary)
              .textAlign(TextAlign.Center)
          }
          .width("100%")
          .height("100%")
          .padding(32)
          .justifyContent(FlexAlign.Center)
          .alignItems(HorizontalAlign.Center)
        } else {
          List({ space: 10, scroller: this.scroller }) {
            LazyForEach(this.timelineSource, (item: ThreadTimelineItem) => {
              ListItem() {
                if (item.kind === "user") {
                  // ---- Official right-aligned user bubble ----
                  Column({ space: 5 }) {
                    Column({ space: 6 }) {
                      if (item.attachments.length > 0) {
                        Row({ space: 6 }) {
                          ForEach(item.attachments, (name: string) => {
                            Text(`📎 ${name}`)
                              .fontSize(11)
                              .fontColor(themeStore.p.userBubbleForeground)
                              .padding({ left: 8, right: 8, top: 3, bottom: 3 })
                              .borderRadius(8)
                              .backgroundColor(`${themeStore.p.userBubbleForeground}20`)
                              .maxLines(1)
                              .textOverflow({ overflow: TextOverflow.Ellipsis })
                          }, (name: string) => name)
                        }
                      }
                      if (item.text.length > 0) {
                        MarkdownView({ text: item.text, variant: "userBubble" })
                      }
                    }
                    .alignItems(HorizontalAlign.Start)
                    .padding({ left: 14, right: 14, top: 10, bottom: 10 })
                    .backgroundColor(themeStore.p.userBubble)
                    .borderRadius(20)

                    Row({ space: 8 }) {
                      if (item.displayTime.length > 0) {
                        Text(item.displayTime)
                          .fontSize(11)
                          .fontColor(themeStore.p.tertiary)
                      }
                      if (item.text.length > 0) {
                        Text(this.copiedId === item.id ? "Copied ✓" : "Copy")
                          .fontSize(11)
                          .fontColor(this.copiedId === item.id ? themeStore.p.done : themeStore.p.tertiary)
                          .onClick(() => {
                            this.copyMessage(item.id, item.text);
                          })
                      }
                    }
                    .padding({ right: 4 })
                  }
                  .width("100%")
                  .padding({ left: 48, right: 4, top: 4 })
                  .alignItems(HorizontalAlign.End)
                } else if (item.kind === "assistant") {
                  // ---- Official full-width assistant prose ----
                  Column({ space: 6 }) {
                    MarkdownView({ text: item.text, variant: "default" })

                    if (!item.streaming) {
                      Row({ space: 10 }) {
                        Text(this.copiedId === item.id ? "✓ Copied" : "Copy")
                          .fontSize(12)
                          .fontColor(this.copiedId === item.id ? themeStore.p.done : themeStore.p.tertiary)
                          .onClick(() => {
                            this.copyMessage(item.id, item.text);
                          })
                        if (item.displayTime.length > 0) {
                          Text(item.displayTime)
                            .fontSize(12)
                            .fontColor(themeStore.p.tertiary)
                        }
                      }
                      .padding({ top: 2 })
                    } else {
                      Row({ space: 6 }) {
                        Text("●")
                          .fontSize(10)
                          .fontColor(themeStore.p.working)
                        Text("Streaming…")
                          .fontSize(11)
                          .fontColor(themeStore.p.muted)
                      }
                    }
                  }
                  .alignItems(HorizontalAlign.Start)
                  .width("100%")
                  .padding({ left: 4, right: 4, top: 4, bottom: 6 })
                } else if (item.kind === "thinking") {
                  // ---- Collapsible Thinking / Reasoning strip ----
                  Column({ space: 6 }) {
                    Row({ space: 8 }) {
                      Text(item.streaming ? "●" : "✦")
                        .fontSize(12)
                        .fontColor(item.streaming ? themeStore.p.working : themeStore.p.muted)
                      Text(item.title)
                        .fontSize(13)
                        .fontWeight(FontWeight.Medium)
                        .fontColor(themeStore.p.muted)
                      if (!this.isExpanded(item.id) && item.subtitle.length > 0) {
                        Text(item.subtitle)
                          .fontSize(12)
                          .fontColor(themeStore.p.tertiary)
                          .maxLines(1)
                          .textOverflow({ overflow: TextOverflow.Ellipsis })
                          .layoutWeight(1)
                      } else {
                        Blank()
                      }
                      Text(this.isExpanded(item.id) ? "▾" : "▸")
                        .fontSize(12)
                        .fontColor(themeStore.p.tertiary)
                    }
                    .width("100%")
                    .padding({ left: 10, right: 10, top: 7, bottom: 7 })
                    .onClick(() => {
                      this.toggleExpanded(item.id);
                    })

                    if (this.isExpanded(item.id) && item.text.length > 0) {
                      Text(item.text)
                        .fontSize(13)
                        .lineHeight(19)
                        .fontColor(themeStore.p.muted)
                        .width("100%")
                        .padding({ left: 12, right: 12, bottom: 10 })
                        .copyOption(CopyOptions.LocalDevice)
                    }
                  }
                  .width("100%")
                  .borderRadius(12)
                  .backgroundColor(themeStore.p.subtle)
                } else if (item.kind === "tool_group") {
                  // ---- Official Collapsible Tool Activity Group ----
                  Column({ space: 4 }) {
                    Row({ space: 8 }) {
                      Text(toolIconGlyph(item.icon))
                        .fontSize(12)
                        .fontWeight(FontWeight.Bold)
                        .fontColor(toolStatusColor(item.toolStatus))
                        .width(18)
                        .textAlign(TextAlign.Center)

                      Text(item.title)
                        .fontSize(13)
                        .fontWeight(FontWeight.Medium)
                        .fontColor(item.streaming ? themeStore.p.foreground : themeStore.p.muted)
                        .maxLines(1)
                        .textOverflow({ overflow: TextOverflow.Ellipsis })

                      if (item.subtitle.length > 0 && item.subtitle !== item.title) {
                        Text(item.subtitle)
                          .fontSize(12)
                          .fontColor(themeStore.p.tertiary)
                          .maxLines(1)
                          .textOverflow({ overflow: TextOverflow.Ellipsis })
                          .layoutWeight(1)
                      } else {
                        Blank()
                      }

                      if (item.streaming) {
                        Text("●")
                          .fontSize(9)
                          .fontColor(themeStore.p.working)
                      }
                      Text(this.isExpanded(item.id) ? "▾" : "▸")
                        .fontSize(12)
                        .fontColor(themeStore.p.tertiary)
                    }
                    .width("100%")
                    .padding({ left: 10, right: 10, top: 8, bottom: 8 })
                    .onClick(() => {
                      this.toggleExpanded(item.id);
                    })

                    if (this.isExpanded(item.id)) {
                      Column({ space: 4 }) {
                        ForEach(item.toolCalls, (tc: ToolCallDetailView) => {
                          Column({ space: 4 }) {
                            Row({ space: 6 }) {
                              Text(toolIconGlyph(tc.icon))
                                .fontSize(11)
                                .fontColor(toolStatusColor(tc.status))
                                .width(16)
                                .textAlign(TextAlign.Center)
                              Text(tc.title)
                                .fontSize(13)
                                .fontColor(themeStore.p.secondary)
                                .maxLines(1)
                                .textOverflow({ overflow: TextOverflow.Ellipsis })
                                .layoutWeight(1)
                              Text(
                                tc.status === "failure"
                                  ? "✕"
                                  : tc.status === "running"
                                    ? "…"
                                    : "✓",
                              )
                                .fontSize(11)
                                .fontColor(toolStatusColor(tc.status))
                              if (tc.command.length > 0 || tc.output.length > 0) {
                                Text(this.isExpanded(tc.id) ? "▾" : "▸")
                                  .fontSize(11)
                                  .fontColor(themeStore.p.tertiary)
                              }
                            }
                            .width("100%")
                            .padding({ left: 8, right: 8, top: 5, bottom: 5 })
                            .onClick(() => {
                              if (tc.command.length > 0 || tc.output.length > 0) {
                                this.toggleExpanded(tc.id);
                              }
                            })

                            if (this.isExpanded(tc.id)) {
                              Column({ space: 6 }) {
                                if (tc.command.length > 0) {
                                  Text(`$ ${tc.command}`)
                                    .fontSize(12)
                                    .fontFamily("monospace")
                                    .fontColor(themeStore.p.foreground)
                                    .width("100%")
                                    .copyOption(CopyOptions.LocalDevice)
                                }
                                if (tc.output.length > 0) {
                                  Scroll() {
                                    Text(tc.output)
                                      .fontSize(11)
                                      .lineHeight(16)
                                      .fontFamily("monospace")
                                      .fontColor(themeStore.p.muted)
                                      .width("100%")
                                      .copyOption(CopyOptions.LocalDevice)
                                  }
                                  .constraintSize({ maxHeight: 180 })
                                  .width("100%")
                                }
                              }
                              .width("100%")
                              .padding(8)
                              .borderRadius(10)
                              .backgroundColor(themeStore.p.codeBackground)
                            }
                          }
                          .width("100%")
                          .borderRadius(10)
                          .backgroundColor(themeStore.p.card)
                        }, (tc: ToolCallDetailView) => `${tc.id}-${tc.status}-${this.isExpanded(tc.id) ? 1 : 0}`)
                      }
                      .width("100%")
                      .padding({ left: 8, right: 8, bottom: 8 })
                    }
                  }
                  .width("100%")
                  .borderRadius(14)
                  .backgroundColor(themeStore.p.subtle)
                  .border({ width: 1, color: themeStore.p.borderSubtle })
                } else if (item.kind === "plan") {
                  // ---- Official Proposed Plan card ----
                  Column({ space: 10 }) {
                    Row({ space: 6 }) {
                      Text("PROPOSED PLAN")
                        .fontSize(11)
                        .fontWeight(FontWeight.Bold)
                        .fontColor(themeStore.p.input)
                        .layoutWeight(1)
                      if (item.toolStatus.length > 0) {
                        Text(item.toolStatus)
                          .fontSize(11)
                          .fontColor(themeStore.p.muted)
                      }
                    }
                    .width("100%")

                    if (item.title.length > 0) {
                      Text(item.title)
                        .fontSize(17)
                        .fontWeight(FontWeight.Bold)
                        .fontColor(themeStore.p.foreground)
                        .width("100%")
                    }

                    MarkdownView({ text: item.text, fontSize: themeStore.bodyFontSize - 1 })

                    if (item.planId.length > 0 && item.toolStatus !== "implemented") {
                      Button("Approve & Implement")
                        .width("100%")
                        .height(42)
                        .fontSize(14)
                        .fontWeight(FontWeight.Bold)
                        .borderRadius(14)
                        .backgroundColor(themeStore.p.primary)
                        .fontColor(themeStore.p.primaryForeground)
                        .onClick(() => {
                          this.onApprovePlan(item.planId);
                        })
                    }
                  }
                  .alignItems(HorizontalAlign.Start)
                  .width("100%")
                  .padding(14)
                  .borderRadius(18)
                  .backgroundColor(themeStore.p.groupedCard)
                  .border({ width: 1, color: themeStore.p.border })
                } else if (item.kind === "divider") {
                  // ---- Context / model-switch divider pill ----
                  Row({ space: 8 }) {
                    Divider().layoutWeight(1).color(themeStore.p.borderSubtle)
                    Text(item.title.length > 0 ? item.title : item.text)
                      .fontSize(11)
                      .fontColor(themeStore.p.tertiary)
                      .maxLines(1)
                    Divider().layoutWeight(1).color(themeStore.p.borderSubtle)
                  }
                  .width("100%")
                  .padding({ top: 6, bottom: 6 })
                } else {
                  // ---- Fallback system / legacy tool notice ----
                  Column({ space: 4 }) {
                    if (item.title.length > 0) {
                      Text(item.title)
                        .fontSize(12)
                        .fontWeight(FontWeight.Medium)
                        .fontColor(themeStore.p.muted)
                    }
                    MarkdownView({ text: item.text, fontSize: themeStore.bodyFontSize - 1 })
                  }
                  .alignItems(HorizontalAlign.Start)
                  .width("100%")
                  .padding(10)
                  .borderRadius(12)
                  .backgroundColor(themeStore.p.subtle)
                }
              }
            }, (item: ThreadTimelineItem) => `${item.id}-${item.text.length}-${item.toolCalls.length}-${item.streaming ? 1 : 0}-${item.toolStatus}`)

            ForEach(this.pendingRequests, (req: PendingRuntimeRequestView) => {
              ListItem() {
                ApprovalCard({
                  request: req,
                  onRespond: (requestId: string, decision: string) => {
                    this.onRespondApproval(requestId, decision);
                  },
                  onSubmitUserInput: (requestId: string, answers: Object) => {
                    this.onSubmitUserInput(requestId, answers);
                  },
                })
              }
            }, (req: PendingRuntimeRequestView) => req.requestId)
          }
          .cachedCount(4)
          .width("100%")
          .constraintSize({ maxWidth: this.chatMaxWidth() })
          .height("100%")
          .padding({ left: 12, right: 12, top: 8, bottom: 16 })
          .scrollBar(BarState.Auto)
          .onReachEnd(() => {
            this.atBottom = true;
          })
          .onScrollIndex((_start: number, end: number) => {
            const total = this.items.length + this.pendingRequests.length;
            this.atBottom = end >= total - 2;
          })
        }

        // Floating Jump-to-Bottom button when scrolled up
        if (!this.atBottom && this.items.length > 3) {
          Button("↓")
            .fontSize(16)
            .fontWeight(FontWeight.Bold)
            .width(38)
            .height(38)
            .padding(0)
            .borderRadius(19)
            .backgroundColor(themeStore.p.groupedCard)
            .fontColor(themeStore.p.foreground)
            .border({ width: 1, color: themeStore.p.border })
            .margin({ right: 14, bottom: 12 })
            .onClick(() => {
              this.scrollToBottom();
            })
        }
      }
      .width("100%")
      .layoutWeight(1)

      // Live working status strip (shows exact active tool or thinking status)
      if (this.isRunning) {
        Row({ space: 8 }) {
          Column()
            .width(8)
            .height(8)
            .borderRadius(4)
            .backgroundColor(themeStore.p.working)
          Text(this.activeToolLabel.length > 0 ? this.activeToolLabel : "Agent working…")
            .fontSize(12)
            .fontWeight(FontWeight.Medium)
            .fontColor(themeStore.p.muted)
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
            .layoutWeight(1)
        }
        .width("100%")
        .padding({ left: 16, right: 16, top: 5, bottom: 3 })
      }
    }
    .width("100%")
    .layoutWeight(1)
    .backgroundColor(themeStore.p.screen)
  }
}
