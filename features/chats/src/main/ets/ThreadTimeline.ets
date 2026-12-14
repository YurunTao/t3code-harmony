/**
 * Thread timeline: a virtualized `List` of turn items. User/assistant messages render through
 * `MarkdownView`; tool calls and plans render as compact cards; items awaiting approval/input mount
 * an `ApprovalCard`. `List` + per-item keys keep long threads smooth (the plan's 120Hz target).
 */

import { themeStore, type ThreadItem } from "t3runtime";
import { MarkdownView } from "./MarkdownView.ets";
import { ApprovalCard } from "./ApprovalCard.ets";

function roleLabel(item: ThreadItem): string {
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
  @Param items: ThreadItem[] = [];
  @Event onRespond: (item: ThreadItem, decision: string) => void = (): void => {};

  build() {
    List({ space: 12 }) {
      ForEach(this.items, (item: ThreadItem) => {
        ListItem() {
          Column({ space: 6 }) {
            Text(roleLabel(item))
              .fontSize(11)
              .fontColor(themeStore.textMuted)

            if (item.kind === "tool" || item.kind === "plan") {
              Column() {
                Text(item.text)
                  .fontSize(13)
                  .fontColor(themeStore.text)
                  .width("100%")
              }
              .alignItems(HorizontalAlign.Start)
              .width("100%")
              .padding(10)
              .backgroundColor(themeStore.colors.messageSurface ?? themeStore.surface)
              .borderRadius(8)
            } else {
              MarkdownView({ text: item.text })
            }

            if (item.awaitingInput) {
              ApprovalCard({
                item,
                onRespond: (decision: string) => {
                  this.onRespond(item, decision);
                },
              })
            }
          }
          .alignItems(HorizontalAlign.Start)
          .width("100%")
        }
      }, (item: ThreadItem) => item.id)
    }
    .width("100%")
    .layoutWeight(1)
    .scrollBar(BarState.Off)
  }
}
