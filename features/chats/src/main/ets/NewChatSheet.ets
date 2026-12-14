/**
 * New-chat sheet: choose project, provider, model, and optional title, then emit `CreateThreadOptions`.
 */

import {
  themeStore,
  type CreateThreadOptions,
  type ProjectRow,
  type ProviderInfoView,
} from "t3runtime";

@ComponentV2
export struct NewChatSheet {
  @Param projects: ProjectRow[] = [];
  @Param providers: ProviderInfoView[] = [];
  @Event onCreate: (options: CreateThreadOptions) => void = (): void => {};
  @Event onDismiss: () => void = (): void => {};

  @Local selectedProjectId: string = "";
  @Local selectedProviderId: string = "";
  @Local titleDraft: string = "";

  aboutToAppear(): void {
    if (this.selectedProjectId.length === 0 && this.projects.length > 0) {
      this.selectedProjectId = this.projects[0].id;
    }
    if (this.selectedProviderId.length === 0 && this.providers.length > 0) {
      this.selectedProviderId = this.providers[0].instanceId;
    }
  }

  private submit(): void {
    if (this.selectedProjectId.length === 0) {
      return;
    }
    const opts: CreateThreadOptions = {
      projectId: this.selectedProjectId,
      title: this.titleDraft.trim().length > 0 ? this.titleDraft.trim() : undefined,
      providerInstanceId: this.selectedProviderId.length > 0 ? this.selectedProviderId : undefined,
    };
    this.onCreate(opts);
  }

  build() {
    Column({ space: 12 }) {
      Text("Title (optional)")
        .fontSize(12)
        .fontColor(themeStore.textMuted)
        .width("100%")

      TextInput({ placeholder: "New chat", text: this.titleDraft })
        .fontSize(14)
        .width("100%")
        .backgroundColor(themeStore.colors.input ?? themeStore.surface)
        .fontColor(themeStore.text)
        .onChange((value: string) => {
          this.titleDraft = value;
        })

      Text("Project")
        .fontSize(12)
        .fontColor(themeStore.textMuted)
        .width("100%")

      if (this.projects.length === 0) {
        Text("No projects found on this environment yet.")
          .fontSize(13)
          .fontColor(themeStore.textMuted)
          .width("100%")
      } else {
        List({ space: 6 }) {
          ForEach(this.projects, (project: ProjectRow) => {
            ListItem() {
              Row() {
                Column({ space: 2 }) {
                  Text(project.title)
                    .fontSize(15)
                    .fontColor(themeStore.text)
                  if (project.workspaceRoot.length > 0) {
                    Text(project.workspaceRoot)
                      .fontSize(11)
                      .fontColor(themeStore.textMuted)
                      .maxLines(1)
                      .textOverflow({ overflow: TextOverflow.Ellipsis })
                  }
                }
                .alignItems(HorizontalAlign.Start)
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
      }

      if (this.providers.length > 0) {
        Text("Agent Provider")
          .fontSize(12)
          .fontColor(themeStore.textMuted)
          .width("100%")

        Row({ space: 8 }) {
          ForEach(this.providers, (provider: ProviderInfoView) => {
            Button(provider.displayName)
              .fontSize(12)
              .backgroundColor(
                provider.instanceId === this.selectedProviderId
                  ? themeStore.accent
                  : (themeStore.colors.secondary ?? themeStore.surface),
              )
              .fontColor(provider.instanceId === this.selectedProviderId ? "#ffffff" : themeStore.text)
              .onClick(() => {
                this.selectedProviderId = provider.instanceId;
              })
          }, (provider: ProviderInfoView) => provider.instanceId)
        }
        .width("100%")
      }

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
            this.submit();
          })
      }
      .width("100%")
    }
    .width("100%")
    .layoutWeight(1)
    .padding(16)
    .backgroundColor(themeStore.colors.canvas ?? themeStore.surface)
  }
}
