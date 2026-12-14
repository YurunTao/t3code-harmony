/**
 * New-chat sheet: pick a project (and, in the full version, provider/model/worktree branch) and create
 * a thread via the facade's `createThread`. The root page presents it with `bindSheet`. Provider/model
 * pickers and worktree options are Gate 0 refinements; project selection + create is the contract here.
 */

import { themeStore, type ProjectRow } from "t3runtime";

@ComponentV2
export struct NewChatSheet {
  @Param projects: ProjectRow[] = [];
  @Event onCreate: (projectId: string) => void = (): void => {};
  @Event onDismiss: () => void = (): void => {};

  @Local selectedProjectId: string = "";

  build() {
    Column({ space: 12 }) {
      Text("New Chat")
        .fontSize(18)
        .fontWeight(FontWeight.Bold)
        .fontColor(themeStore.text)

      Text("Project")
        .fontSize(12)
        .fontColor(themeStore.textMuted)
        .width("100%")

      List({ space: 6 }) {
        ForEach(this.projects, (project: ProjectRow) => {
          ListItem() {
            Row() {
              Text(project.title)
                .fontSize(15)
                .fontColor(themeStore.text)
                .layoutWeight(1)
              if (project.id === this.selectedProjectId) {
                Text("✓").fontSize(15).fontColor(themeStore.accent)
              }
            }
            .width("100%")
            .padding(12)
            .backgroundColor(
              project.id === this.selectedProjectId
                ? (themeStore.colors.accentSurface ?? themeStore.surface)
                : themeStore.surface,
            )
            .borderRadius(8)
            .onClick(() => {
              this.selectedProjectId = project.id;
            })
          }
        }, (project: ProjectRow) => project.id)
      }
      .layoutWeight(1)

      Row({ space: 12 }) {
        Button("Cancel")
          .fontSize(14)
          .layoutWeight(1)
          .backgroundColor(themeStore.colors.secondary ?? themeStore.surface)
          .fontColor(themeStore.text)
          .onClick(() => {
            this.onDismiss();
          })
        Button("Create")
          .fontSize(14)
          .layoutWeight(1)
          .backgroundColor(themeStore.accent)
          .fontColor("#ffffff")
          .enabled(this.selectedProjectId.length > 0)
          .onClick(() => {
            if (this.selectedProjectId.length > 0) {
              this.onCreate(this.selectedProjectId);
            }
          })
      }
      .width("100%")
    }
    .width("100%")
    .height("100%")
    .padding(16)
    .backgroundColor(themeStore.colors.canvas ?? themeStore.surface)
  }
}
