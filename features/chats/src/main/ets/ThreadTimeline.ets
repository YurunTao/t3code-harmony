/**
 * Official T3 Code thread timeline (`apps/mobile-nitro/src/features/thread/Timeline.tsx` parity):
 *  - Bulletproof scroll pinning: NEVER yanks the user back to the bottom after dragging/scrolling up
 *    (even inside a tall streaming assistant message). Tracks `ScrollSource`, negative `scrollOffset`,
 *    `onScrollStop` + `scroller.isAtEnd()`, and `maintainVisibleContentPosition(true)`.
 *  - Official visual rhythm & vector iconography (`T3Icon` Tabler SVGs):
 *      - Right-aligned rounded-20 user bubbles with image attachments, timestamp & icon-only copy
 *      - Full-width assistant prose with icon-only copy, timestamp & animated streaming pulse
 *      - Ultra-compact default-collapsed Thinking & Tool Activity rows with vector icons & live timer
 *      - Proposed Plan cards, resolved Question/Answer history rows, context dividers
 *  - Floating circular frosted Jump-to-Bottom (`↓`) button with haptic feedback
 */

import {
  formatDisplayTimestamp,
  hapticsManager,
  localizePlanStatus,
  localizeToolSummary,
  preferencesStore,
  T3RuntimeClient,
  themeStore,
  tr,
  type MessageAttachmentView,
  type PendingRuntimeRequestView,
  type ThreadTimelineItem,
  type ToolCallDetailView,
  type ToolCategoryIcon,
  type ToolCallVisibilityPref,
} from "t3runtime";
import { T3Icon, type T3IconName } from "uikit";
import { MarkdownView } from "./MarkdownView.ets";
import { RemoteImageCard } from "./RemoteImageCard.ets";

function toolIconName(icon: ToolCategoryIcon): T3IconName {
  if (icon === "thinking") {
    return "brain";
  }
  if (icon === "command") {
    return "terminal";
  }
  if (icon === "edit") {
    return "edit";
  }
  if (icon === "read") {
    return "eye";
  }
  if (icon === "search") {
    return "search";
  }
  if (icon === "browser") {
    return "world";
  }
  if (icon === "agent") {
    return "robot";
  }
  return "tool";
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
    a.attachmentItems.length === b.attachmentItems.length &&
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

function isUserScrollSource(source: ScrollSource): boolean {
  return (
    source === ScrollSource.DRAG ||
    source === ScrollSource.FLING ||
    source === ScrollSource.SCROLL_BAR ||
    source === ScrollSource.SCROLL_BAR_FLING ||
    source === ScrollSource.EDGE_EFFECT
  );
}

@ComponentV2
export struct ThreadTimeline {
  @Param environmentId: string = "";
  @Param threadId: string = "";
  @Param cwd: string = "";
  @Param items: ThreadTimelineItem[] = [];
  @Param pendingRequests: PendingRuntimeRequestView[] = [];
  @Param isRunning: boolean = false;
  @Param activeToolLabel: string = "";
  @Param revision: number = 0;
  @Param toolCallVisibility: ToolCallVisibilityPref = "showAll";
  /** Extra space reserved at the bottom so content scrolls cleanly behind the floating Composer. */
  @Param bottomContentOffset: number = 0;
  @Event onRespondApproval: (requestId: string, decision: string) => void = (): void => {};
  @Event onSubmitUserInput: (requestId: string, answers: Object) => void = (): void => {};
  @Event onApprovePlan: (planId: string) => void = (): void => {};
  @Event onOpenImage: (url: string, caption: string) => void = (): void => {};

  private scroller: Scroller = new Scroller();
  private timelineSource: TimelineDataSource = new TimelineDataSource();
  @Local expandedIds: Record<string, boolean> = {};
  @Local copiedId: string = "";
  @Local showJumpToBottom: boolean = false;
  @Local pulseBright: boolean = true;

  // Non-reactive scroll state machine so scrolling stays 120Hz with zero unnecessary re-renders.
  private pinnedToBottom: boolean = true;
  private userScrolling: boolean = false;
  private userScrollCooldownUntil: number = 0;
  private programmaticScrollUntil: number = 0;
  private lastStreamScrollAt: number = 0;
  private lastThreadId: string = "";
  private lastItemCount: number = 0;
  private scrollTimerId: number = -1;
  private copyTimerId: number = -1;
  private pulseTimerId: number = -1;

  aboutToAppear(): void {
    this.lastThreadId = this.threadId;
    this.lastItemCount = this.items.length;
    this.timelineSource.update(this.computeVisibleItems());
    this.syncPulseTimer();
    if (this.items.length > 0) {
      this.scheduleScrollToBottom(80, true);
    }
  }

  aboutToDisappear(): void {
    this.clearScrollTimer();
    if (this.copyTimerId !== -1) {
      clearTimeout(this.copyTimerId);
      this.copyTimerId = -1;
    }
    this.stopPulseTimer();
  }

  private clearScrollTimer(): void {
    if (this.scrollTimerId !== -1) {
      clearTimeout(this.scrollTimerId);
      this.scrollTimerId = -1;
    }
  }

  private stopPulseTimer(): void {
    if (this.pulseTimerId !== -1) {
      clearInterval(this.pulseTimerId);
      this.pulseTimerId = -1;
    }
    this.pulseBright = true;
  }

  private syncPulseTimer(): void {
    if (this.isRunning) {
      if (this.pulseTimerId === -1) {
        this.pulseTimerId = setInterval(() => {
          this.pulseBright = !this.pulseBright;
        }, 700);
      }
    } else {
      this.stopPulseTimer();
    }
  }

  @Monitor("isRunning")
  onRunningChanged(): void {
    this.syncPulseTimer();
  }

  private isNearBottom(): boolean {
    try {
      return this.scroller.isAtEnd();
    } catch {
      return false;
    }
  }

  private scheduleScrollToBottom(delayMs: number, force: boolean): void {
    if (!force && (!this.pinnedToBottom || this.userScrolling || Date.now() < this.userScrollCooldownUntil)) {
      return;
    }
    this.clearScrollTimer();
    this.scrollTimerId = setTimeout(() => {
      this.scrollTimerId = -1;
      if (!force && (!this.pinnedToBottom || this.userScrolling || Date.now() < this.userScrollCooldownUntil)) {
        return;
      }
      this.scrollToBottom(force);
    }, delayMs);
  }

  @Monitor("threadId", "revision", "items", "toolCallVisibility")
  onTimelineChange(): void {
    const switched = this.threadId !== this.lastThreadId;
    const prevCount = this.lastItemCount;
    const grew = this.items.length > prevCount;
    const lastKind = this.items.length > 0 ? this.items[this.items.length - 1].kind : "";
    this.lastThreadId = this.threadId;
    this.lastItemCount = this.items.length;
    this.timelineSource.update(this.computeVisibleItems());

    if (switched) {
      this.expandedIds = {};
      this.pinnedToBottom = true;
      this.userScrolling = false;
      this.userScrollCooldownUntil = 0;
      this.showJumpToBottom = false;
      this.scheduleScrollToBottom(70, true);
      return;
    }

    // Sending a new user message always snaps back down to follow the fresh turn.
    if (grew && lastKind === "user") {
      this.pinnedToBottom = true;
      this.showJumpToBottom = false;
      this.userScrollCooldownUntil = 0;
      this.scheduleScrollToBottom(40, true);
      return;
    }

    // During streaming or incoming assistant updates: ONLY follow when genuinely pinned at bottom!
    const now = Date.now();
    if (
      this.pinnedToBottom &&
      !this.userScrolling &&
      now >= this.userScrollCooldownUntil &&
      (grew || this.isRunning) &&
      now - this.lastStreamScrollAt >= 120
    ) {
      this.lastStreamScrollAt = now;
      this.scheduleScrollToBottom(40, false);
    }
  }

  private scrollToBottom(force: boolean = false): void {
    if (!force && (!this.pinnedToBottom || this.userScrolling || Date.now() < this.userScrollCooldownUntil)) {
      return;
    }
    try {
      this.programmaticScrollUntil = Date.now() + 260;
      this.scroller.scrollEdge(Edge.Bottom);
      if (force) {
        this.pinnedToBottom = true;
        this.showJumpToBottom = false;
      }
    } catch {
      // scroller not attached yet
    }
  }

  private handleUserScrollUp(): void {
    // Immediately cancel any pending auto-scroll timer the moment the user drags upward,
    // even if still inside a tall last assistant message!
    this.clearScrollTimer();
    this.pinnedToBottom = false;
    this.userScrollCooldownUntil = Date.now() + 360;
    if (!this.showJumpToBottom) {
      this.showJumpToBottom = true;
    }
  }

  private isExpanded(id: string): boolean {
    return this.expandedIds[id] === true;
  }

  private toggleExpanded(id: string): void {
    hapticsManager.tap();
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
    hapticsManager.success();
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
    }, 1200);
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
        if (
          item.kind === "user" ||
          item.kind === "assistant" ||
          item.kind === "plan" ||
          item.kind === "question_answer" ||
          item.awaitingInput
        ) {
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

  private safeEndOffset(): number {
    // Clamp offset so ArkUI never resets both offsets to 0 on short viewports.
    return Math.max(16, Math.min(260, Math.round(this.bottomContentOffset) + 12));
  }

  build() {
    Column() {
      Stack({ alignContent: Alignment.BottomEnd }) {
        if (this.items.length === 0 && this.pendingRequests.length === 0) {
          Column({ space: 8 }) {
            Text(this.isRunning ? tr("Starting turn…", "正在开始回合…") : tr("No conversation yet", "还没有对话"))
              .fontSize(18)
              .fontWeight(FontWeight.Bold)
              .fontColor(themeStore.p.foreground)
            Text(
              tr(
                "Ask the agent to inspect the repo, run a command, or continue the active thread.",
                "让智能体查看代码、执行命令，或继续当前会话。",
              ),
            )
              .fontSize(14)
              .lineHeight(20)
              .fontColor(themeStore.p.secondary)
              .textAlign(TextAlign.Center)
              .constraintSize({ maxWidth: 320 })
          }
          .width("100%")
          .height("100%")
          .padding({ left: 28, right: 28, bottom: this.safeEndOffset() })
          .justifyContent(FlexAlign.Center)
          .alignItems(HorizontalAlign.Center)
        } else {
          List({ space: 4, scroller: this.scroller }) {
            LazyForEach(this.timelineSource, (item: ThreadTimelineItem) => {
              ListItem() {
                if (item.kind === "user") {
                  // ---- Official right-aligned user bubble (apps/mobile-nitro Timeline.tsx) ----
                  Column({ space: 5 }) {
                    if (item.attachmentItems.length > 0) {
                      Column({ space: 6 }) {
                        ForEach(item.attachmentItems, (att: MessageAttachmentView, attIdx: number) => {
                          if (att.isImage) {
                            RemoteImageCard({
                              environmentId: this.environmentId,
                              threadId: this.threadId,
                              cwd: this.cwd,
                              kind: "attachment",
                              urlOrPath: att.dataUrl,
                              attachmentId: att.id,
                              fileName: att.name,
                              mimeType: att.mimeType,
                              caption: "",
                              maxHeight: 210,
                              onOpenFullScreen: (url: string, caption: string) => {
                                this.onOpenImage(url, caption);
                              },
                            })
                          } else {
                            Row({ space: 6 }) {
                              T3Icon({ name: "paperclip", iconSize: 13, color: themeStore.p.secondary })
                              Text(att.name)
                                .fontSize(12)
                                .fontColor(themeStore.p.secondary)
                                .maxLines(1)
                                .textOverflow({ overflow: TextOverflow.Ellipsis })
                            }
                            .padding({ left: 10, right: 10, top: 6, bottom: 6 })
                            .borderRadius(10)
                            .backgroundColor(themeStore.p.cardAlt)
                          }
                        }, (att: MessageAttachmentView, attIdx: number) => `${att.id || att.name}-${attIdx}`)
                      }
                      .width("100%")
                      .constraintSize({ maxWidth: 300 })
                      .alignItems(HorizontalAlign.End)
                    }

                    if (item.text.length > 0) {
                      Column({ space: 6 }) {
                        MarkdownView({
                          text: item.text,
                          variant: "userBubble",
                          environmentId: this.environmentId,
                          threadId: this.threadId,
                          cwd: this.cwd,
                          onOpenImage: (url: string, caption: string) => {
                            this.onOpenImage(url, caption);
                          },
                        })
                      }
                      .alignItems(HorizontalAlign.Start)
                      .padding({ left: 14, right: 14, top: 10, bottom: 10 })
                      .backgroundColor(themeStore.p.userBubble)
                      .borderRadius(20)
                    }

                    Row({ space: 4 }) {
                      if (item.createdAt.length > 0 || item.displayTime.length > 0) {
                        Text(formatDisplayTimestamp(item.createdAt, item.displayTime))
                          .fontSize(12)
                          .fontWeight(FontWeight.Medium)
                          .fontColor(themeStore.p.secondary)
                      }
                      if (item.text.length > 0) {
                        Row() {
                          T3Icon({
                            name: this.copiedId === item.id ? "check" : "copy",
                            iconSize: 13,
                            color: this.copiedId === item.id ? themeStore.p.done : themeStore.p.tertiary,
                          })
                        }
                        .width(26)
                        .height(26)
                        .borderRadius(13)
                        .justifyContent(FlexAlign.Center)
                        .alignItems(VerticalAlign.Center)
                        .onClick(() => {
                          this.copyMessage(item.id, item.text);
                        })
                      }
                    }
                    .alignItems(VerticalAlign.Center)
                    .padding({ right: 2 })
                  }
                  .width("100%")
                  .padding({ left: 52, right: 4, top: 12 })
                  .alignItems(HorizontalAlign.End)
                } else if (item.kind === "assistant") {
                  // ---- Official full-width assistant prose ----
                  Column({ space: 6 }) {
                    MarkdownView({
                      text: item.text,
                      variant: "default",
                      environmentId: this.environmentId,
                      threadId: this.threadId,
                      cwd: this.cwd,
                      onOpenImage: (url: string, caption: string) => {
                        this.onOpenImage(url, caption);
                      },
                    })

                    if (!item.streaming) {
                      Row({ space: 6 }) {
                        if (item.text.length > 0) {
                          Row() {
                            T3Icon({
                              name: this.copiedId === item.id ? "check" : "copy",
                              iconSize: 14,
                              color: this.copiedId === item.id ? themeStore.p.done : themeStore.p.tertiary,
                            })
                          }
                          .width(28)
                          .height(28)
                          .borderRadius(14)
                          .justifyContent(FlexAlign.Center)
                          .alignItems(VerticalAlign.Center)
                          .onClick(() => {
                            this.copyMessage(item.id, item.text);
                          })
                        }
                        if (item.createdAt.length > 0 || item.displayTime.length > 0) {
                          Text(formatDisplayTimestamp(item.createdAt, item.displayTime))
                            .fontSize(12)
                            .fontWeight(FontWeight.Medium)
                            .fontColor(themeStore.p.secondary)
                        }
                      }
                      .alignItems(VerticalAlign.Center)
                      .padding({ top: 1 })
                    } else {
                      Row({ space: 6 }) {
                        Column()
                          .width(6)
                          .height(6)
                          .borderRadius(3)
                          .backgroundColor(themeStore.p.working)
                          .opacity(this.pulseBright ? 1 : 0.3)
                          .animation({ duration: 500, curve: Curve.EaseInOut })
                        Text(tr("Generating…", "正在输出…"))
                          .fontSize(12)
                          .fontColor(themeStore.p.muted)
                          .opacity(this.pulseBright ? 0.95 : 0.5)
                          .animation({ duration: 500, curve: Curve.EaseInOut })
                      }
                      .alignItems(VerticalAlign.Center)
                      .padding({ top: 2 })
                    }
                  }
                  .alignItems(HorizontalAlign.Start)
                  .width("100%")
                  .padding({ left: 4, right: 4, top: 6, bottom: 10 })
                } else if (item.kind === "thinking") {
                  // ---- Official ultra-compact Thinking strip ----
                  Column({ space: 4 }) {
                    Row({ space: 6 }) {
                      T3Icon({
                        name: "brain",
                        iconSize: 14,
                        color: item.streaming ? themeStore.p.foreground : themeStore.p.tertiary,
                      })
                      Text(item.streaming ? tr("Thinking…", "思考中…") : tr("Thought", "已思考"))
                        .fontSize(13)
                        .fontColor(item.streaming ? themeStore.p.foreground : themeStore.p.muted)
                        .opacity(item.streaming ? (this.pulseBright ? 1 : 0.45) : 1)
                        .animation({ duration: 500, curve: Curve.EaseInOut })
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
                      T3Icon({
                        name: this.isExpanded(item.id) ? "chevron_up" : "chevron_down",
                        iconSize: 12,
                        color: themeStore.p.tertiary,
                      })
                    }
                    .width("100%")
                    .constraintSize({ minHeight: 28 })
                    .alignItems(VerticalAlign.Center)
                    .padding({ left: 6, right: 4, top: 2, bottom: 2 })
                    .onClick(() => {
                      this.toggleExpanded(item.id);
                    })

                    if (this.isExpanded(item.id) && item.text.length > 0) {
                      Text(item.text)
                        .fontSize(12)
                        .lineHeight(18)
                        .fontColor(themeStore.p.muted)
                        .width("100%")
                        .padding({ left: 12, right: 8, top: 4, bottom: 6 })
                        .border({ width: { left: 2 }, color: themeStore.p.borderSubtle })
                        .copyOption(CopyOptions.LocalDevice)
                    }
                  }
                  .width("100%")
                } else if (item.kind === "tool_group") {
                  // ---- Official WorkToggle row (default collapsed, crisp vector icons) ----
                  Column({ space: 4 }) {
                    Row({ space: 6 }) {
                      Row() {
                        T3Icon({
                          name: toolIconName(item.icon),
                          iconSize: 14,
                          color: item.streaming
                            ? (this.pulseBright ? themeStore.p.foreground : themeStore.p.muted)
                            : toolStatusColor(item.toolStatus),
                        })
                      }
                      .width(18)
                      .justifyContent(FlexAlign.Center)

                      Text(localizeToolSummary(item.title))
                        .fontSize(13)
                        .fontWeight(item.streaming ? FontWeight.Medium : FontWeight.Normal)
                        .fontColor(item.streaming ? themeStore.p.foreground : themeStore.p.muted)
                        .opacity(item.streaming ? (this.pulseBright ? 1 : 0.45) : 1)
                        .animation({ duration: 500, curve: Curve.EaseInOut })
                        .maxLines(1)
                        .textOverflow({ overflow: TextOverflow.Ellipsis })

                      if (item.subtitle.length > 0 && item.subtitle !== item.title) {
                        Text(localizeToolSummary(item.subtitle))
                          .fontSize(12)
                          .fontColor(themeStore.p.tertiary)
                          .maxLines(1)
                          .textOverflow({ overflow: TextOverflow.Ellipsis })
                          .layoutWeight(1)
                      } else {
                        Blank()
                      }

                      T3Icon({
                        name: this.isExpanded(item.id) ? "chevron_up" : "chevron_down",
                        iconSize: 12,
                        color: themeStore.p.tertiary,
                      })
                    }
                    .width("100%")
                    .constraintSize({ minHeight: 30 })
                    .alignItems(VerticalAlign.Center)
                    .padding({ left: 6, right: 4, top: 2, bottom: 2 })
                    .onClick(() => {
                      this.toggleExpanded(item.id);
                    })

                    if (this.isExpanded(item.id)) {
                      Column({ space: 3 }) {
                        ForEach(item.toolCalls, (tc: ToolCallDetailView) => {
                          Column({ space: 3 }) {
                            Row({ space: 6 }) {
                              Row() {
                                T3Icon({
                                  name: toolIconName(tc.icon),
                                  iconSize: 12,
                                  color: toolStatusColor(tc.status),
                                })
                              }
                              .width(16)
                              .justifyContent(FlexAlign.Center)
                              Text(localizeToolSummary(tc.title))
                                .fontSize(12)
                                .fontColor(themeStore.p.secondary)
                                .maxLines(1)
                                .textOverflow({ overflow: TextOverflow.Ellipsis })
                                .layoutWeight(1)
                              T3Icon({
                                name:
                                  tc.status === "failure"
                                    ? "alert_circle"
                                    : tc.status === "running"
                                      ? "circle_dashed"
                                      : "check",
                                iconSize: 12,
                                color: toolStatusColor(tc.status),
                              })
                              if (tc.command.length > 0 || tc.output.length > 0) {
                                T3Icon({
                                  name: this.isExpanded(tc.id) ? "chevron_up" : "chevron_down",
                                  iconSize: 11,
                                  color: themeStore.p.tertiary,
                                })
                              }
                            }
                            .width("100%")
                            .alignItems(VerticalAlign.Center)
                            .padding({ left: 6, right: 6, top: 5, bottom: 5 })
                            .onClick(() => {
                              if (tc.command.length > 0 || tc.output.length > 0) {
                                this.toggleExpanded(tc.id);
                              }
                            })

                            if (this.isExpanded(tc.id)) {
                              Column({ space: 4 }) {
                                if (tc.command.length > 0) {
                                  Text(`$ ${tc.command}`)
                                    .fontSize(11)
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
                                      .fontFamily(tc.icon === "thinking" ? "" : "monospace")
                                      .fontColor(themeStore.p.muted)
                                      .width("100%")
                                      .copyOption(CopyOptions.LocalDevice)
                                  }
                                  .constraintSize({ maxHeight: 160 })
                                  .width("100%")
                                }
                              }
                              .width("100%")
                              .padding(8)
                              .borderRadius(8)
                              .backgroundColor(themeStore.p.codeBackground)
                            }
                          }
                          .width("100%")
                          .borderRadius(10)
                          .backgroundColor(themeStore.p.subtle)
                        }, (tc: ToolCallDetailView) => `${tc.id}-${tc.status}-${this.isExpanded(tc.id) ? 1 : 0}`)
                      }
                      .width("100%")
                      .padding({ left: 10, right: 2, top: 2, bottom: 4 })
                      .border({ width: { left: 2 }, color: themeStore.p.borderSubtle })
                    }
                  }
                  .width("100%")
                } else if (item.kind === "plan") {
                  // ---- Official Proposed Plan card ----
                  Column({ space: 10 }) {
                    Row({ space: 6 }) {
                      Text(tr("PROPOSED PLAN", "执行计划"))
                        .fontSize(11)
                        .fontWeight(FontWeight.Bold)
                        .fontColor(themeStore.p.input)
                        .layoutWeight(1)
                      if (item.toolStatus.length > 0) {
                        Text(localizePlanStatus(item.toolStatus))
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

                    MarkdownView({
                      text: item.text,
                      fontSize: themeStore.bodyFontSize - 1,
                      environmentId: this.environmentId,
                      threadId: this.threadId,
                      cwd: this.cwd,
                      onOpenImage: (url: string, caption: string) => {
                        this.onOpenImage(url, caption);
                      },
                    })

                    if (item.planId.length > 0 && item.toolStatus !== "implemented") {
                      Button(tr("Approve & Implement", "批准并执行"))
                        .width("100%")
                        .height(42)
                        .fontSize(14)
                        .fontWeight(FontWeight.Bold)
                        .borderRadius(14)
                        .backgroundColor(themeStore.p.primary)
                        .fontColor(themeStore.p.primaryForeground)
                        .onClick(() => {
                          hapticsManager.impact();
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
                } else if (item.kind === "question_answer") {
                  // ---- Resolved Ask-Question / User-Input History Row ----
                  Column({ space: 6 }) {
                    Row({ space: 8 }) {
                      T3Icon({ name: "message_question", iconSize: 15, color: themeStore.p.input })

                      Text(
                        item.subtitle.length > 0
                          ? `${tr("Answered", "已回答")} · ${item.subtitle}`
                          : tr("Answered question", "已回答问题"),
                      )
                        .fontSize(13)
                        .fontWeight(FontWeight.Medium)
                        .fontColor(themeStore.p.foreground)
                        .maxLines(this.isExpanded(item.id) ? 4 : 1)
                        .textOverflow({ overflow: TextOverflow.Ellipsis })
                        .layoutWeight(1)

                      T3Icon({
                        name: this.isExpanded(item.id) ? "chevron_up" : "chevron_right",
                        iconSize: 12,
                        color: themeStore.p.tertiary,
                      })
                    }
                    .width("100%")
                    .alignItems(VerticalAlign.Center)
                    .onClick(() => {
                      this.toggleExpanded(item.id);
                    })

                    if (this.isExpanded(item.id) && item.text.length > 0) {
                      Text(item.text)
                        .fontSize(13)
                        .lineHeight(19)
                        .fontColor(themeStore.p.secondary)
                        .width("100%")
                        .padding({ top: 4 })
                        .copyOption(CopyOptions.LocalDevice)
                    }
                  }
                  .alignItems(HorizontalAlign.Start)
                  .width("100%")
                  .padding({ left: 12, right: 12, top: 9, bottom: 9 })
                  .borderRadius(14)
                  .backgroundColor(themeStore.p.groupedCard)
                  .border({ width: 1, color: themeStore.p.borderSubtle })
                } else if (item.kind === "divider") {
                  // ---- Context / model-switch divider pill ----
                  Row({ space: 8 }) {
                    Divider().layoutWeight(1).color(themeStore.p.borderSubtle)
                    Text(localizeToolSummary(item.title.length > 0 ? item.title : item.text))
                      .fontSize(11)
                      .fontColor(themeStore.p.tertiary)
                      .maxLines(1)
                    Divider().layoutWeight(1).color(themeStore.p.borderSubtle)
                  }
                  .width("100%")
                  .padding({ top: 6, bottom: 6 })
                } else {
                  // ---- Fallback system notice ----
                  Column({ space: 4 }) {
                    if (item.title.length > 0) {
                      Text(item.title)
                        .fontSize(12)
                        .fontWeight(FontWeight.Medium)
                        .fontColor(themeStore.p.muted)
                    }
                    MarkdownView({
                      text: item.text,
                      fontSize: themeStore.bodyFontSize - 1,
                      environmentId: this.environmentId,
                      threadId: this.threadId,
                      cwd: this.cwd,
                      onOpenImage: (url: string, caption: string) => {
                        this.onOpenImage(url, caption);
                      },
                    })
                  }
                  .alignItems(HorizontalAlign.Start)
                  .width("100%")
                  .padding(10)
                  .borderRadius(12)
                  .backgroundColor(themeStore.p.subtle)
                }
              }
            }, (item: ThreadTimelineItem) => `${item.id}-${item.text.length}-${item.toolCalls.length}-${item.attachmentItems.length}-${item.streaming ? 1 : 0}-${item.toolStatus}`)
          }
          .cachedCount(6)
          .maintainVisibleContentPosition(true)
          .contentStartOffset(4)
          .contentEndOffset(this.safeEndOffset())
          .width("100%")
          .constraintSize({ maxWidth: this.chatMaxWidth() })
          .height("100%")
          .padding({ left: 12, right: 12 })
          .scrollBar(BarState.Auto)
          .edgeEffect(EdgeEffect.Spring)
          .onWillScroll((scrollOffset: number, _scrollState: ScrollState, scrollSource: ScrollSource) => {
            if (isUserScrollSource(scrollSource) && scrollOffset < -0.5) {
              this.handleUserScrollUp();
            }
          })
          .onScrollStart(() => {
            if (Date.now() > this.programmaticScrollUntil) {
              this.userScrolling = true;
            }
          })
          .onDidScroll((scrollOffset: number, scrollState: ScrollState) => {
            if (scrollState !== ScrollState.Idle) {
              if (scrollOffset < -1.0 && Date.now() > this.programmaticScrollUntil) {
                this.handleUserScrollUp();
              } else if (scrollOffset > 0.5 && this.isNearBottom() && !this.userScrolling) {
                this.pinnedToBottom = true;
                if (this.showJumpToBottom) {
                  this.showJumpToBottom = false;
                }
              }
            }
          })
          .onScrollStop(() => {
            this.userScrolling = false;
            if (this.isNearBottom()) {
              this.pinnedToBottom = true;
              this.showJumpToBottom = false;
            } else if (Date.now() > this.programmaticScrollUntil) {
              this.pinnedToBottom = false;
              this.showJumpToBottom = true;
            }
          })
        }

        // Official floating Jump-to-Bottom pill hovering smoothly above the Composer
        if (this.showJumpToBottom && this.items.length > 0) {
          Row() {
            T3Icon({ name: "arrow_down", iconSize: 18, color: themeStore.p.foreground })
          }
          .width(40)
          .height(40)
          .borderRadius(20)
          .justifyContent(FlexAlign.Center)
          .alignItems(VerticalAlign.Center)
          .backgroundColor(themeStore.p.groupedCard)
          .border({ width: 1, color: themeStore.p.border })
          .shadow({ radius: 14, color: "#30000000", offsetX: 0, offsetY: 4 })
          .margin({ right: 16, bottom: Math.max(14, this.bottomContentOffset + 12) })
          .transition(
            TransitionEffect.OPACITY.combine(TransitionEffect.scale({ x: 0.85, y: 0.85 }))
              .animation({ duration: 160, curve: Curve.FastOutSlowIn }),
          )
          .onClick(() => {
            hapticsManager.tap();
            this.scrollToBottom(true);
          })
        }
      }
      .width("100%")
      .layoutWeight(1)
      .alignContent(Alignment.BottomEnd)
    }
    .width("100%")
    .layoutWeight(1)
    .alignItems(HorizontalAlign.Center)
  }
}
