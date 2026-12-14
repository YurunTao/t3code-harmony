/**
 * Official New-Chat sheet: select project (with monogram), scrollable agent providers, model,
 * interaction mode (Build / Plan), runtime mode (Full / Auto / Supervised), and optional title.
 */

import {
  themeStore,
  tr,
  type CreateThreadOptions,
  type ProjectRow,
  type ProviderInfoView,
  type ProviderModelView,
} from "t3runtime";

@ComponentV2
export struct NewChatSheet {
  @Param projects: ProjectRow[] = [];
  @Param providers: ProviderInfoView[] = [];
  @Param initialProjectId: string = "";
  @Event onCreate: (options: CreateThreadOptions) => void = (): void => {};
  @Event onDismiss: () => void = (): void => {};

  @Local selectedProjectId: string = "";
  @Local selectedProviderId: string = "";
  @Local selectedModelId: string = "";
  @Local interactionMode: "default" | "plan" = "default";
  @Local runtimeMode: "approval-required" | "auto-accept-edits" | "auto" | "full-access" = "full-access";
  @Local titleDraft: string = "";

  aboutToAppear(): void {
    if (this.initialProjectId.length > 0) {
      this.selectedProjectId = this.initialProjectId;
    } else if (this.selectedProjectId.length === 0 && this.projects.length > 0) {
      this.selectedProjectId = this.projects[0].id;
    }
    if (this.selectedProviderId.length === 0 && this.providers.length > 0) {
      this.pickProvider(this.providers[0]);
    }
  }

  private pickProvider(provider: ProviderInfoView): void {
    this.selectedProviderId = provider.instanceId;
    this.selectedModelId =
      provider.defaultModel.length > 0
        ? provider.defaultModel
        : provider.models.length > 0
          ? provider.models[0].id
          : "";
  }

  private selectedProvider(): ProviderInfoView | null {
    for (let i = 0; i < this.providers.length; i++) {
      if (this.providers[i].instanceId === this.selectedProviderId) {
        return this.providers[i];
      }
    }
    return this.providers.length > 0 ? this.providers[0] : null;
  }

  private currentModels(): ProviderModelView[] {
    const p = this.selectedProvider();
    return p !== null ? p.models : [];
  }

  private submit(): void {
    if (this.selectedProjectId.length === 0) {
      return;
    }
    const opts: CreateThreadOptions = {
      projectId: this.selectedProjectId,
      title: this.titleDraft.trim().length > 0 ? this.titleDraft.trim() : undefined,
      providerInstanceId: this.selectedProviderId.length > 0 ? this.selectedProviderId : undefined,
      model: this.selectedModelId.length > 0 ? this.selectedModelId : undefined,
      runtimeMode: this.runtimeMode,
      interactionMode: this.interactionMode,
    };
    this.onCreate(opts);
  }

  build() {
    Column({ space: 12 }) {
      Scroll() {
        Column({ space: 14 }) {
          Column({ space: 6 }) {
            Text(tr("TITLE (OPTIONAL)", "会话标题（可选）"))
              .fontSize(11)
              .fontWeight(FontWeight.Bold)
              .fontColor(themeStore.p.muted)
              .width("100%")
            TextInput({ placeholder: tr("New chat", "新建对话"), text: this.titleDraft })
              .fontSize(14)
              .height(42)
              .borderRadius(14)
              .width("100%")
              .backgroundColor(themeStore.p.inputBackground)
              .fontColor(themeStore.p.foreground)
              .placeholderColor(themeStore.p.placeholder)
              .onChange((value: string) => {
                this.titleDraft = value;
              })
          }
          .width("100%")

          // Project picker
          Column({ space: 6 }) {
            Text(tr(`PROJECT (${this.projects.length})`, `项目 (${this.projects.length})`))
              .fontSize(11)
              .fontWeight(FontWeight.Bold)
              .fontColor(themeStore.p.muted)
              .width("100%")

            if (this.projects.length === 0) {
              Text(tr("No projects found on this environment yet.", "当前环境暂未找到项目。"))
                .fontSize(13)
                .fontColor(themeStore.p.muted)
                .width("100%")
            } else {
              Column({ space: 6 }) {
                ForEach(this.projects, (project: ProjectRow) => {
                  Row({ space: 10 }) {
                    Column() {
                      Text(project.monogramInitial)
                        .fontSize(12)
                        .fontWeight(FontWeight.Bold)
                        .fontColor(project.monogramFg)
                    }
                    .width(28)
                    .height(28)
                    .borderRadius(8)
                    .backgroundColor(project.monogramBg)
                    .justifyContent(FlexAlign.Center)
                    .alignItems(HorizontalAlign.Center)

                    Column({ space: 2 }) {
                      Text(project.title)
                        .fontSize(15)
                        .fontWeight(project.id === this.selectedProjectId ? FontWeight.Bold : FontWeight.Medium)
                        .fontColor(themeStore.p.foreground)
                      if (project.workspaceRoot.length > 0) {
                        Text(project.workspaceRoot)
                          .fontSize(11)
                          .fontColor(themeStore.p.muted)
                          .maxLines(1)
                          .textOverflow({ overflow: TextOverflow.Ellipsis })
                      }
                    }
                    .alignItems(HorizontalAlign.Start)
                    .layoutWeight(1)

                    if (project.id === this.selectedProjectId) {
                      Text("✓")
                        .fontSize(16)
                        .fontWeight(FontWeight.Bold)
                        .fontColor(themeStore.p.primary)
                    }
                  }
                  .width("100%")
                  .padding(12)
                  .backgroundColor(
                    project.id === this.selectedProjectId
                      ? themeStore.p.threadSelected
                      : themeStore.p.groupedCard,
                  )
                  .borderRadius(14)
                  .border({
                    width: 1,
                    color:
                      project.id === this.selectedProjectId
                        ? themeStore.p.primary
                        : themeStore.p.borderSubtle,
                  })
                  .onClick(() => {
                    this.selectedProjectId = project.id;
                  })
                }, (project: ProjectRow) => `${project.id}-${project.id === this.selectedProjectId ? 1 : 0}`)
              }
              .width("100%")
            }
          }
          .width("100%")

          // Horizontally scrollable Agent Providers
          if (this.providers.length > 0) {
            Column({ space: 6 }) {
              Text(tr(`AGENT PROVIDER (${this.providers.length})`, `模型提供商 (${this.providers.length})`))
                .fontSize(11)
                .fontWeight(FontWeight.Bold)
                .fontColor(themeStore.p.muted)
                .width("100%")

              Scroll() {
                Row({ space: 8 }) {
                  ForEach(this.providers, (provider: ProviderInfoView) => {
                    Button(provider.displayName)
                      .fontSize(13)
                      .height(34)
                      .borderRadius(12)
                      .backgroundColor(
                        provider.instanceId === this.selectedProviderId
                          ? themeStore.p.primary
                          : themeStore.p.groupedCard,
                      )
                      .fontColor(
                        provider.instanceId === this.selectedProviderId
                          ? themeStore.p.primaryForeground
                          : themeStore.p.foreground,
                      )
                      .onClick(() => {
                        this.pickProvider(provider);
                      })
                  }, (provider: ProviderInfoView) => `${provider.instanceId}-${provider.instanceId === this.selectedProviderId ? 1 : 0}`)
                }
              }
              .scrollable(ScrollDirection.Horizontal)
              .scrollBar(BarState.Off)
              .width("100%")
            }
            .width("100%")
          }

          // Model pills for chosen provider
          if (this.currentModels().length > 0) {
            Column({ space: 6 }) {
              Text(tr("MODEL", "模型"))
                .fontSize(11)
                .fontWeight(FontWeight.Bold)
                .fontColor(themeStore.p.muted)
                .width("100%")
              Scroll() {
                Row({ space: 6 }) {
                  ForEach(this.currentModels(), (m: ProviderModelView) => {
                    Button(m.name)
                      .fontSize(12)
                      .height(32)
                      .borderRadius(12)
                      .backgroundColor(
                        m.id === this.selectedModelId ? themeStore.p.primary : themeStore.p.cardAlt,
                      )
                      .fontColor(
                        m.id === this.selectedModelId ? themeStore.p.primaryForeground : themeStore.p.foreground,
                      )
                      .onClick(() => {
                        this.selectedModelId = m.id;
                      })
                  }, (m: ProviderModelView) => `${m.id}-${m.id === this.selectedModelId ? 1 : 0}`)
                }
              }
              .scrollable(ScrollDirection.Horizontal)
              .scrollBar(BarState.Off)
              .width("100%")
            }
            .width("100%")
          }

          // Mode & Permissions
          Row({ space: 8 }) {
            Button(tr("Build", "执行模式"))
              .fontSize(12)
              .height(34)
              .borderRadius(12)
              .layoutWeight(1)
              .backgroundColor(this.interactionMode === "default" ? themeStore.p.primary : themeStore.p.cardAlt)
              .fontColor(
                this.interactionMode === "default" ? themeStore.p.primaryForeground : themeStore.p.foreground,
              )
              .onClick(() => {
                this.interactionMode = "default";
              })
            Button(tr("Plan", "计划模式"))
              .fontSize(12)
              .height(34)
              .borderRadius(12)
              .layoutWeight(1)
              .backgroundColor(this.interactionMode === "plan" ? themeStore.p.input : themeStore.p.cardAlt)
              .fontColor(this.interactionMode === "plan" ? "#ffffff" : themeStore.p.foreground)
              .onClick(() => {
                this.interactionMode = "plan";
              })
          }
          .width("100%")

          Row({ space: 6 }) {
            Button(tr("Full access", "完全权限"))
              .fontSize(11)
              .height(32)
              .borderRadius(10)
              .layoutWeight(1)
              .backgroundColor(this.runtimeMode === "full-access" ? themeStore.p.primary : themeStore.p.cardAlt)
              .fontColor(
                this.runtimeMode === "full-access" ? themeStore.p.primaryForeground : themeStore.p.foreground,
              )
              .onClick(() => {
                this.runtimeMode = "full-access";
              })
            Button(tr("Auto", "自动"))
              .fontSize(11)
              .height(32)
              .borderRadius(10)
              .layoutWeight(1)
              .backgroundColor(this.runtimeMode === "auto" ? themeStore.p.primary : themeStore.p.cardAlt)
              .fontColor(this.runtimeMode === "auto" ? themeStore.p.primaryForeground : themeStore.p.foreground)
              .onClick(() => {
                this.runtimeMode = "auto";
              })
            Button(tr("Supervised", "人工审批"))
              .fontSize(11)
              .height(32)
              .borderRadius(10)
              .layoutWeight(1)
              .backgroundColor(
                this.runtimeMode === "approval-required" ? themeStore.p.primary : themeStore.p.cardAlt,
              )
              .fontColor(
                this.runtimeMode === "approval-required" ? themeStore.p.primaryForeground : themeStore.p.foreground,
              )
              .onClick(() => {
                this.runtimeMode = "approval-required";
              })
          }
          .width("100%")
        }
        .width("100%")
        .padding({ bottom: 16 })
      }
      .layoutWeight(1)
      .width("100%")

      Row({ space: 10 }) {
        Button(tr("Cancel", "取消"))
          .fontSize(15)
          .height(44)
          .borderRadius(14)
          .layoutWeight(1)
          .backgroundColor(themeStore.p.cardAlt)
          .fontColor(themeStore.p.foreground)
          .onClick(() => {
            this.onDismiss();
          })
        Button(tr("Create Chat", "创建对话"))
          .fontSize(15)
          .fontWeight(FontWeight.Bold)
          .height(44)
          .borderRadius(14)
          .layoutWeight(1)
          .backgroundColor(themeStore.p.primary)
          .fontColor(themeStore.p.primaryForeground)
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
    .backgroundColor(themeStore.p.screen)
  }
}
