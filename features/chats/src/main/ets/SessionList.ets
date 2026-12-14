/**
 * Session list (the workspace sidebar): paired environments with live phase dots, search filter,
 * and threads sorted newest-first with pinned/status badges.
 */

import { themeStore, type EnvironmentSummary, type ThreadRow } from "t3runtime";

function phaseColor(phase: string): string {
  if (phase === "connected") {
    return "#22c55e";
  }
  if (phase === "connecting" || phase === "backoff") {
    return "#f59e0b";
  }
  if (phase === "blocked") {
    return "#ef4444";
  }
  return "#888888";
}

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
  @Event onAddEnvironment: () => void = (): void => {};

  @Local filterText: string = "";

  private filteredThreads(): ThreadRow[] {
    const query = this.filterText.trim().toLowerCase();
    const list = this.threads.slice();
    list.sort((a: ThreadRow, b: ThreadRow) => {
      if (a.pinned !== b.pinned) {
        return a.pinned ? -1 : 1;
      }
      return a.updatedAt < b.updatedAt ? 1 : a.updatedAt > b.updatedAt ? -1 : 0;
    });
    if (query.length === 0) {
      return list;
    }
    return list.filter((row: ThreadRow) => row.title.toLowerCase().includes(query));
  }

  @Builder
  sectionHeader(title: string) {
    Text(title)
      .fontSize(12)
      .fontWeight(FontWeight.Medium)
      .fontColor(themeStore.textMuted)
      .width("100%")
      .padding({ left: 12, right: 12, top: 8, bottom: 4 })
  }

  build() {
    Column() {
      Row({ space: 6 }) {
        Text("Environments")
          .fontSize(14)
          .fontWeight(FontWeight.Bold)
          .fontColor(themeStore.text)
          .layoutWeight(1)
        Button("Pair")
          .fontSize(12)
          .height(28)
          .backgroundColor(themeStore.colors.secondary ?? themeStore.surface)
          .fontColor(themeStore.text)
          .onClick(() => {
            this.onAddEnvironment();
          })
        Button("+")
          .fontSize(16)
          .width(34)
          .height(28)
          .padding(0)
          .backgroundColor(themeStore.accent)
          .fontColor("#ffffff")
          .onClick(() => {
            this.onNewChat();
          })
      }
      .width("100%")
      .padding({ left: 12, right: 10, top: 10, bottom: 6 })

      if (this.environments.length === 0) {
        Text("No environments paired yet. Tap Pair to connect your computer.")
          .fontSize(12)
          .fontColor(themeStore.textMuted)
          .padding({ left: 12, right: 12, top: 6, bottom: 8 })
          .width("100%")
      } else {
        List({ space: 2 }) {
          ForEach(this.environments, (env: EnvironmentSummary) => {
            ListItem() {
              Row({ space: 8 }) {
                Text("●")
                  .fontSize(10)
                  .fontColor(phaseColor(env.phase))
                Column({ space: 2 }) {
                  Text(env.label.length > 0 ? env.label : env.environmentId)
                    .fontSize(14)
                    .maxLines(1)
                    .textOverflow({ overflow: TextOverflow.Ellipsis })
                    .fontColor(
                      env.environmentId === this.selectedEnvironmentId ? themeStore.accent : themeStore.text,
                    )
                  Text(env.phase)
                    .fontSize(11)
                    .fontColor(themeStore.textMuted)
                }
                .alignItems(HorizontalAlign.Start)
                .layoutWeight(1)
              }
              .width("100%")
              .padding({ left: 12, right: 12, top: 8, bottom: 8 })
              .backgroundColor(
                env.environmentId === this.selectedEnvironmentId
                  ? (themeStore.colors.accentSurface ?? themeStore.surface)
                  : "transparent",
              )
              .borderRadius(6)
              .onClick(() => {
                this.onSelectEnvironment(env.environmentId);
              })
            }
          }, (env: EnvironmentSummary) => `${env.environmentId}-${env.phase}`)
        }
        .height(this.environments.length > 2 ? 126 : this.environments.length * 50)
      }

      Divider()

      Text(`Threads (${this.threads.length})`)
        .fontSize(12)
        .fontWeight(FontWeight.Medium)
        .fontColor(themeStore.textMuted)
        .width("100%")
        .padding({ left: 12, right: 12, top: 8, bottom: 4 })

      TextInput({ placeholder: "Filter threads…", text: this.filterText })
        .fontSize(13)
        .height(34)
        .margin({ left: 10, right: 10, bottom: 6 })
        .backgroundColor(themeStore.colors.input ?? themeStore.surface)
        .fontColor(themeStore.text)
        .placeholderColor(themeStore.textMuted)
        .onChange((value: string) => {
          this.filterText = value;
        })

      if (this.filteredThreads().length === 0) {
        Text(this.selectedEnvironmentId.length === 0 ? "Select an environment" : "No threads yet — tap + to start")
          .fontSize(12)
          .fontColor(themeStore.textMuted)
          .padding(12)
          .layoutWeight(1)
      } else {
        List({ space: 2 }) {
          ForEach(this.filteredThreads(), (row: ThreadRow) => {
            ListItem() {
              Column({ space: 2 }) {
                Row({ space: 6 }) {
                  if (row.pinned) {
                    Text("★").fontSize(11).fontColor(themeStore.accent)
                  }
                  Text(row.title)
                    .fontSize(14)
                    .maxLines(1)
                    .textOverflow({ overflow: TextOverflow.Ellipsis })
                    .fontColor(row.id === this.selectedThreadId ? themeStore.accent : themeStore.text)
                    .layoutWeight(1)
                }
                .width("100%")
                if (row.status !== "idle" && row.status !== "unknown") {
                  Text(row.status)
                    .fontSize(11)
                    .fontColor(
                      row.status === "running" || row.status === "waiting"
                        ? themeStore.accent
                        : themeStore.textMuted,
                    )
                }
              }
              .alignItems(HorizontalAlign.Start)
              .width("100%")
              .padding({ left: 12, right: 12, top: 8, bottom: 8 })
              .backgroundColor(
                row.id === this.selectedThreadId
                  ? (themeStore.colors.accentSurface ?? themeStore.surface)
                  : "transparent",
              )
              .borderRadius(6)
              .onClick(() => {
                this.onSelectThread(row);
              })
            }
          }, (row: ThreadRow) => `${row.id}-${row.status}-${row.updatedAt}`)
        }
        .layoutWeight(1)
        .padding({ left: 4, right: 4 })
      }

      if (this.status === "cached" || this.status === "synchronizing") {
        Text(`Sync: ${this.status}`)
          .fontSize(11)
          .fontColor(themeStore.textMuted)
          .padding({ left: 12, right: 12, top: 6, bottom: 8 })
          .width("100%")
      }
    }
    .width("100%")
    .height("100%")
    .backgroundColor(themeStore.colors.sidebar ?? themeStore.surface)
  }
}
