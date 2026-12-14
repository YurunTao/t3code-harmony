/**
 * Pull request list. Presentational; the entry binds it to ForgeStore.pullRequests.
 */

import { localizeForgeState, themeStore, tr } from "t3runtime";
import type { PullRequestRow, PullRequestState } from "./ForgeModels.ets";

function stateColor(state: PullRequestState): string {
  if (state === "merged") {
    return "#8957e5";
  }
  if (state === "closed") {
    return themeStore.error;
  }
  return themeStore.accent;
}

@ComponentV2
export struct PullRequestList {
  @Param pullRequests: PullRequestRow[] = [];
  @Event onSelect: (id: string) => void = (): void => {};

  build() {
    Column() {
      if (this.pullRequests.length === 0) {
        Column({ space: 6 }) {
          Text(tr("No pull requests found", "暂无拉取请求 (PR)"))
            .fontSize(15)
            .fontColor(themeStore.text)
          Text(
            tr(
              "Open or recent PRs for the active workspace repository appear here.",
              "当前工作区仓库中打开或最近的 PR 会显示在这里。",
            ),
          )
            .fontSize(12)
            .fontColor(themeStore.textMuted)
        }
        .width("100%")
        .layoutWeight(1)
        .justifyContent(FlexAlign.Center)
        .padding(24)
      } else {
        List({ space: 6 }) {
          ForEach(this.pullRequests, (pr: PullRequestRow) => {
            ListItem() {
              Column({ space: 4 }) {
                Text(`#${pr.number}  ${pr.title}`)
                  .fontSize(14)
                  .fontColor(themeStore.text)
                  .maxLines(1)
                  .textOverflow({ overflow: TextOverflow.Ellipsis })
                  .width("100%")
                Row({ space: 8 }) {
                  Text(localizeForgeState(pr.state))
                    .fontSize(11)
                    .fontColor(stateColor(pr.state))
                  Text(pr.author)
                    .fontSize(11)
                    .fontColor(themeStore.textMuted)
                  Text(pr.checksSummary)
                    .fontSize(11)
                    .fontColor(themeStore.textMuted)
                    .layoutWeight(1)
                }
                .width("100%")
              }
              .alignItems(HorizontalAlign.Start)
              .width("100%")
              .padding(10)
              .backgroundColor(themeStore.surface)
              .borderRadius(8)
              .onClick(() => {
                this.onSelect(pr.id);
              })
            }
          }, (pr: PullRequestRow) => pr.id)
        }
        .width("100%")
        .layoutWeight(1)
        .padding(8)
      }
    }
    .width("100%")
    .height("100%")
  }
}
