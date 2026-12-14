/**
 * Git panel: branch state (ahead/behind), pull & refresh actions, changed files, and recent commits.
 */

import { themeStore, tr } from "t3runtime";
import type { CommitRow, DiffFileRow, GitStatus } from "./WorkspaceModels.ets";

function fileSign(file: DiffFileRow): string {
  if (file.kind === "added") {
    return "+";
  }
  if (file.kind === "deleted") {
    return "−";
  }
  if (file.kind === "renamed") {
    return "R";
  }
  return "M";
}

@ComponentV2
export struct GitPanel {
  @Param gitStatus: GitStatus | null = null;
  @Param commits: CommitRow[] = [];
  @Param loading: boolean = false;
  @Event onSelectFile: (path: string) => void = (): void => {};
  @Event onRefresh: () => void = (): void => {};
  @Event onPull: () => void = (): void => {};

  build() {
    Column({ space: 8 }) {
      Row({ space: 6 }) {
        Text(
          this.gitStatus === null || this.gitStatus.branch.length === 0
            ? tr("No Git repo", "未检测到 Git 仓库")
            : this.gitStatus.branch,
        )
          .fontSize(14)
          .fontWeight(FontWeight.Bold)
          .fontColor(themeStore.text)
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
          .layoutWeight(1)
        if (this.gitStatus !== null && (this.gitStatus.ahead > 0 || this.gitStatus.behind > 0)) {
          Text(`↑${this.gitStatus.ahead} ↓${this.gitStatus.behind}`)
            .fontSize(11)
            .fontColor(themeStore.textMuted)
        }
        Button(tr("Pull", "拉取"))
          .fontSize(11)
          .height(26)
          .backgroundColor(themeStore.colors.secondary ?? themeStore.surface)
          .fontColor(themeStore.text)
          .enabled(!this.loading)
          .onClick(() => {
            this.onPull();
          })
        Button("↻")
          .fontSize(14)
          .height(26)
          .width(34)
          .padding(0)
          .backgroundColor(themeStore.colors.secondary ?? themeStore.surface)
          .fontColor(themeStore.text)
          .onClick(() => {
            this.onRefresh();
          })
      }
      .width("100%")
      .padding({ left: 12, right: 10, top: 10 })

      Text(
        tr(
          `Changes (${this.gitStatus === null ? 0 : this.gitStatus.files.length})`,
          `变更文件 (${this.gitStatus === null ? 0 : this.gitStatus.files.length})`,
        ),
      )
        .fontSize(12)
        .fontColor(themeStore.textMuted)
        .width("100%")
        .padding({ left: 12 })

      if (this.gitStatus === null || this.gitStatus.files.length === 0) {
        Text(this.loading ? tr("Loading status…", "正在加载状态…") : tr("Working tree clean", "工作区干净，无未提交变更"))
          .fontSize(12)
          .fontColor(themeStore.textMuted)
          .padding(12)
          .layoutWeight(1)
      } else {
        List({ space: 2 }) {
          ForEach(this.gitStatus.files, (file: DiffFileRow) => {
            ListItem() {
              Row({ space: 6 }) {
                Text(fileSign(file))
                  .fontSize(12)
                  .fontFamily("monospace")
                  .fontColor(
                    file.kind === "added" ? "#26a641" : file.kind === "deleted" ? "#f47174" : themeStore.accent,
                  )
                  .width(16)
                Text(file.path)
                  .fontSize(13)
                  .fontColor(themeStore.text)
                  .maxLines(1)
                  .textOverflow({ overflow: TextOverflow.Ellipsis })
                  .layoutWeight(1)
                if (file.additions > 0 || file.deletions > 0) {
                  Text(`+${file.additions} -${file.deletions}`)
                    .fontSize(11)
                    .fontFamily("monospace")
                    .fontColor(themeStore.textMuted)
                }
              }
              .width("100%")
              .padding({ left: 12, right: 10, top: 8, bottom: 8 })
              .onClick(() => {
                this.onSelectFile(file.path);
              })
            }
          }, (file: DiffFileRow) => `${file.path}-${file.additions}-${file.deletions}`)
        }
        .layoutWeight(1)
      }

      if (this.commits.length > 0) {
        Divider()
        Text(tr("Recent commits", "最近提交"))
          .fontSize(12)
          .fontColor(themeStore.textMuted)
          .width("100%")
          .padding({ left: 12 })
        List({ space: 2 }) {
          ForEach(this.commits, (commit: CommitRow) => {
            ListItem() {
              Column({ space: 2 }) {
                Text(commit.summary)
                  .fontSize(13)
                  .fontColor(themeStore.text)
                  .maxLines(1)
                  .textOverflow({ overflow: TextOverflow.Ellipsis })
                Text(`${commit.id} · ${commit.timestamp}`)
                  .fontSize(11)
                  .fontColor(themeStore.textMuted)
              }
              .alignItems(HorizontalAlign.Start)
              .width("100%")
              .padding({ left: 12, right: 10, top: 6, bottom: 6 })
            }
          }, (commit: CommitRow) => commit.id)
        }
        .height(160)
      }
    }
    .width("100%")
    .height("100%")
    .backgroundColor(themeStore.colors.sidebar ?? themeStore.surface)
  }
}
