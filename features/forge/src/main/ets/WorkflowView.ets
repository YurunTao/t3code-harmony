/**
 * Workflow run monitor (CI / agent workflow runs). Presentational; bound to ForgeStore.workflows.
 */

import { localizeForgeState, themeStore, tr } from "t3runtime";
import type { WorkflowRunRow, WorkflowStatus } from "./ForgeModels.ets";

function statusColor(status: WorkflowStatus): string {
  if (status === "success") {
    return "#26a641";
  }
  if (status === "failure") {
    return themeStore.error;
  }
  if (status === "running" || status === "queued") {
    return themeStore.colors.warningForeground ?? themeStore.text;
  }
  return themeStore.textMuted;
}

@ComponentV2
export struct WorkflowView {
  @Param runs: WorkflowRunRow[] = [];

  build() {
    Column() {
      if (this.runs.length === 0) {
        Column({ space: 6 }) {
          Text(tr("No workflow runs", "暂无工作流运行记录"))
            .fontSize(15)
            .fontColor(themeStore.text)
          Text(
            tr(
              "Live workflow executions from the connected server appear here.",
              "已连接主机上的实时工作流执行记录会显示在这里。",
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
          ForEach(this.runs, (run: WorkflowRunRow) => {
            ListItem() {
              Row({ space: 8 }) {
                Column({ space: 2 }) {
                  Text(run.name)
                    .fontSize(14)
                    .fontColor(themeStore.text)
                    .maxLines(1)
                    .textOverflow({ overflow: TextOverflow.Ellipsis })
                  Text(run.branch)
                    .fontSize(11)
                    .fontColor(themeStore.textMuted)
                }
                .alignItems(HorizontalAlign.Start)
                .layoutWeight(1)
                Text(localizeForgeState(run.status))
                  .fontSize(12)
                  .fontColor(statusColor(run.status))
              }
              .width("100%")
              .padding(10)
              .backgroundColor(themeStore.surface)
              .borderRadius(8)
            }
          }, (run: WorkflowRunRow) => run.id)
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
