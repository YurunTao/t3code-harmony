/**
 * Issue list (GitHub/Linear/forge issues). Presentational; bound to ForgeStore.issues.
 */

import { localizeForgeState, themeStore, tr } from "t3runtime";
import type { IssueRow } from "./ForgeModels.ets";

@ComponentV2
export struct IssueList {
  @Param issues: IssueRow[] = [];
  @Event onSelect: (id: string) => void = (): void => {};

  build() {
    Column() {
      if (this.issues.length === 0) {
        Column({ space: 6 }) {
          Text(tr("No issues found", "暂无议题"))
            .fontSize(15)
            .fontColor(themeStore.text)
          Text(tr("Issues for the selected project repository appear here.", "当前项目仓库的议题会显示在这里。"))
            .fontSize(12)
            .fontColor(themeStore.textMuted)
        }
        .width("100%")
        .layoutWeight(1)
        .justifyContent(FlexAlign.Center)
        .padding(24)
      } else {
        List({ space: 6 }) {
          ForEach(this.issues, (issue: IssueRow) => {
            ListItem() {
              Column({ space: 4 }) {
                Text(`#${issue.number}  ${issue.title}`)
                  .fontSize(14)
                  .fontColor(themeStore.text)
                  .maxLines(1)
                  .textOverflow({ overflow: TextOverflow.Ellipsis })
                  .width("100%")
                Row({ space: 6 }) {
                  Text(localizeForgeState(issue.state))
                    .fontSize(11)
                    .fontColor(issue.state === "open" ? themeStore.accent : themeStore.textMuted)
                  Text(issue.author)
                    .fontSize(11)
                    .fontColor(themeStore.textMuted)
                  ForEach(issue.labels, (label: string) => {
                    Text(label)
                      .fontSize(10)
                      .fontColor(themeStore.colors.accentSurfaceForeground ?? themeStore.textMuted)
                      .padding({ left: 6, right: 6, top: 2, bottom: 2 })
                      .backgroundColor(themeStore.colors.accentSurface ?? themeStore.surface)
                      .borderRadius(6)
                  }, (label: string) => label)
                }
                .width("100%")
              }
              .alignItems(HorizontalAlign.Start)
              .width("100%")
              .padding(10)
              .backgroundColor(themeStore.surface)
              .borderRadius(8)
              .onClick(() => {
                this.onSelect(issue.id);
              })
            }
          }, (issue: IssueRow) => issue.id)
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
