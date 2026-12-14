/**
 * Git panel: branch state (ahead/behind), changed files, and recent commits. Presentational — the
 * entry binds it to WorkspaceStore. Phase 2 data wiring is a documented facade extension point.
 */

import { themeStore } from "t3runtime";
import type { CommitRow, DiffFileRow, GitStatus } from "./WorkspaceModels.ets";

function fileLabel(file: DiffFileRow): string {
  const sign = file.kind === "added" ? "+" : file.kind === "deleted" ? "−" : "M";
  return `${sign} ${file.path}`;
}

@ComponentV2
export struct GitPanel {
  @Param gitStatus: GitStatus | null = null;
  @Param commits: CommitRow[] = [];
  @Event onSelectFile: (path: string) => void = (): void => {};

  build() {
    Column({ space: 8 }) {
      Row({ space: 8 }) {
        Text(this.gitStatus === null ? "—" : this.gitStatus.branch)
          .fontSize(15)
          .fontWeight(FontWeight.Medium)
          .fontColor(themeStore.text)
        if (this.gitStatus !== null && !this.gitStatus.clean) {
          Text(`↑${this.gitStatus.ahead} ↓${this.gitStatus.behind}`)
            .fontSize(12)
            .fontColor(themeStore.textMuted)
        }
      }
      .width("100%")
      .padding({ left: 12, right: 12, top: 12 })

      Text("Changes")
        .fontSize(12)
        .fontColor(themeStore.textMuted)
        .width("100%")
        .padding({ left: 12 })

      List({ space: 2 }) {
        ForEach(this.gitStatus === null ? [] : this.gitStatus.files, (file: DiffFileRow) => {
          ListItem() {
            Text(fileLabel(file))
              .fontSize(13)
              .fontColor(themeStore.text)
              .width("100%")
              .padding(8)
              .onClick(() => {
                this.onSelectFile(file.path);
              })
          }
        }, (file: DiffFileRow) => file.path)
      }
      .layoutWeight(1)

      if (this.commits.length > 0) {
        Divider()
        Text("Recent commits")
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
                Text(`${commit.author} · ${commit.timestamp}`)
                  .fontSize(11)
                  .fontColor(themeStore.textMuted)
              }
              .alignItems(HorizontalAlign.Start)
              .width("100%")
              .padding(8)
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
