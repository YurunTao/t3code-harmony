/**
 * Pull request list. Presentational; the entry binds it to ForgeStore.pullRequests. Tapping a PR opens
 * its detail (checks, review guide, submit review) — a Phase 4 refinement.
 */

import { themeStore } from "t3runtime";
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
              Text(pr.state)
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
    .height("100%")
    .padding(8)
  }
}
