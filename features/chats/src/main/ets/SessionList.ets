/**
 * Session list (the workspace sidebar): paired environments and the selected environment's threads.
 * Presentational — it receives plain rows + callbacks and the root page binds them to the stores, so
 * this component stays reusable and testable. Status dots / unread / pin / search are Gate 0 refinements.
 */

import { themeStore, type EnvironmentSummary, type ThreadRow } from "t3runtime";

@ComponentV2
export struct SessionList {
  @Param environments: EnvironmentSummary[] = [];
  @Param threads: ThreadRow[] = [];
  @Param selectedEnvironmentId: string = "";
  @Param selectedThreadId: string = "";
  @Param status: string = "empty";
  @Event onSelectEnvironment: (environmentId: string) => void = (): void => {};
  @Event onSelectThread: (row: ThreadRow) => void = (): void => {};
  @Event onNewChat: () => void = (): void => {};

  @Builder
  sectionHeader(title: string) {
    Text(title)
      .fontSize(12)
      .fontColor(themeStore.textMuted)
      .margin({ top: 10, bottom: 4 })
  }

  build() {
    Column() {
      Row() {
        Text("Sessions")
          .fontSize(16)
          .fontWeight(FontWeight.Bold)
          .fontColor(themeStore.text)
          .layoutWeight(1)
        Button("+")
          .fontSize(16)
          .width(32)
          .height(32)
          .onClick(() => {
            this.onNewChat();
          })
      }
      .width("100%")
      .padding({ left: 12, right: 8, top: 12 })

      List({ space: 2 }) {
        ForEach(this.environments, (env: EnvironmentSummary) => {
          ListItem() {
            Text(env.label.length > 0 ? env.label : env.environmentId)
              .fontSize(14)
              .fontColor(
                env.environmentId === this.selectedEnvironmentId ? themeStore.accent : themeStore.text,
              )
              .width("100%")
              .padding(10)
              .onClick(() => {
                this.onSelectEnvironment(env.environmentId);
              })
          }
        }, (env: EnvironmentSummary) => env.environmentId)
      }
      .height(120)

      this.sectionHeader("Threads")

      List({ space: 2 }) {
        ForEach(this.threads, (row: ThreadRow) => {
          ListItem() {
            Column({ space: 2 }) {
              Text(row.title)
                .fontSize(14)
                .maxLines(1)
                .textOverflow({ overflow: TextOverflow.Ellipsis })
                .fontColor(row.id === this.selectedThreadId ? themeStore.accent : themeStore.text)
              Text(row.status)
                .fontSize(11)
                .fontColor(themeStore.textMuted)
            }
            .alignItems(HorizontalAlign.Start)
            .width("100%")
            .padding(10)
            .onClick(() => {
              this.onSelectThread(row);
            })
          }
        }, (row: ThreadRow) => row.id)
      }
      .layoutWeight(1)

      if (this.status === "cached" || this.status === "synchronizing") {
        Text(this.status)
          .fontSize(11)
          .fontColor(themeStore.textMuted)
          .margin(8)
      }
    }
    .width("100%")
    .height("100%")
    .backgroundColor(themeStore.colors.sidebar ?? themeStore.surface)
  }
}
