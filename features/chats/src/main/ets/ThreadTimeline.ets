/**
 * Thread timeline: virtualized `List` of live-streamed `ThreadTimelineItem`s plus pending approval cards.
 */

import {
  themeStore,
  type PendingRuntimeRequestView,
  type ThreadTimelineItem,
} from "t3runtime";
import { MarkdownView } from "./MarkdownView.ets";
import { ApprovalCard } from "./ApprovalCard.ets";

function roleLabel(item: ThreadTimelineItem): string {
  if (item.title.length > 0) {
    return item.title;
  }
  if (item.kind === "user") {
    return "You";
  }
  if (item.kind === "assistant") {
    return "Assistant";
  }
  if (item.kind === "tool") {
    return "Tool";
  }
  if (item.kind === "plan") {
    return "Plan";
  }
  return "System";
}

@ComponentV2
export struct ThreadTimeline {
  @Param items: ThreadTimelineItem[] = [];
  @Param pendingRequests: PendingRuntimeRequestView[] = [];
  @Param isRunning: boolean = false;
  @Event onRespondApproval: (requestId: string, decision: string) => void = (): void => {};

  build() {
    Column() {
      List({ space: 12 }) {
        ForEach(this.items, (item: ThreadTimelineItem) => {
          ListItem() {
            Column({ space: 6 }) {
              Row({ space: 6 }) {
                Text(roleLabel(item))
                  .fontSize(11)
                  .fontWeight(FontWeight.Medium)
                  .fontColor(item.kind === "user" ? themeStore.accent : themeStore.textMuted)
                  .maxLines(1)
                  .textOverflow({ overflow: TextOverflow.Ellipsis })
                  .layoutWeight(1)
                if (item.toolStatus.length > 0) {
                  Text(item.toolStatus)
                    .fontSize(10)
                    .fontColor(themeStore.textMuted)
                }
                if (item.streaming) {
                  Text("● streaming")
                    .fontSize(10)
                    .fontColor(themeStore.accent)
                }
              }
              .width("100%")

              if (item.kind === "tool") {
                Column({ space: 4 }) {
                  Text(item.text)
                    .fontSize(12)
                    .fontFamily("monospace")
                    .fontColor(themeStore.text)
                    .width("100%")
                    .maxLines(8)
                    .textOverflow({ overflow: TextOverflow.Ellipsis })
                }
                .alignItems(HorizontalAlign.Start)
                .width("100%")
                .padding(10)
                .backgroundColor(themeStore.colors.codeBackground ?? themeStore.surface)
                .borderRadius(8)
              } else if (item.kind === "plan") {
                Column({ space: 4 }) {
                  MarkdownView({ text: item.text, fontSize: 14 })
                }
                .alignItems(HorizontalAlign.Start)
                .width("100%")
                .padding(12)
                .backgroundColor(themeStore.colors.messageSurface ?? themeStore.surface)
                .borderRadius(8)
              } else if (item.kind === "user") {
                Column() {
                  MarkdownView({ text: item.text })
                }
                .alignItems(HorizontalAlign.Start)
                .width("100%")
                .padding(10)
                .backgroundColor(themeStore.colors.messageSurface ?? themeStore.surface)
                .borderRadius(10)
              } else {
                MarkdownView({ text: item.text })
              }
            }
            .alignItems(HorizontalAlign.Start)
            .width("100%")
          }
        }, (item: ThreadTimelineItem) => `${item.id}-${item.text.length}-${item.streaming ? 1 : 0}`)

        ForEach(this.pendingRequests, (req: PendingRuntimeRequestView) => {
          ListItem() {
            ApprovalCard({
              request: req,
              onRespond: (requestId: string, decision: string) => {
                this.onRespondApproval(requestId, decision);
              },
            })
          }
        }, (req: PendingRuntimeRequestView) => req.requestId)
      }
      .width("100%")
      .layoutWeight(1)
      .padding({ left: 12, right: 12, top: 8, bottom: 8 })
      .scrollBar(BarState.Auto)

      if (this.isRunning) {
        Row({ space: 6 }) {
          Text("●")
            .fontSize(11)
            .fontColor(themeStore.accent)
          Text("Agent working…")
            .fontSize(12)
            .fontColor(themeStore.textMuted)
        }
        .width("100%")
        .padding({ left: 14, right: 14, top: 4, bottom: 4 })
      }
    }
    .width("100%")
    .layoutWeight(1)
  }
}
