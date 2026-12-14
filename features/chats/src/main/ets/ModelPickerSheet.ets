/**
 * Official Model & Permissions Picker Sheet (`apps/mobile-nitro/src/features/modelPicker/ModelPicker.tsx`).
 *
 * Dynamically reads each model's server-advertised reasoning effort choices (e.g. Low / Medium / High /
 * Extra High / Max — zero hardcoded effort list!) and supports searching across all configured providers,
 * switching models, and changing runtime permission modes.
 */

import {
  activeLanguage,
  localizeEffortChoice,
  themeStore,
  tr,
  type EffortChoiceView,
  type ModelSelectionInput,
  type ProviderInfoView,
  type ProviderModelView,
} from "t3runtime";

interface ModelEntry {
  readonly providerInstanceId: string;
  readonly providerDriver: string;
  readonly providerLabel: string;
  readonly modelId: string;
  readonly modelName: string;
  readonly effortOptionId: string;
  readonly effortChoices: EffortChoiceView[];
}

@ComponentV2
export struct ModelPickerSheet {
  @Param providers: ProviderInfoView[] = [];
  @Param currentProviderInstanceId: string = "";
  @Param currentModelId: string = "";
  @Param currentEffort: string = "";
  @Param currentRuntimeMode: string = "full-access";
  @Event onSelectModel: (selection: ModelSelectionInput) => void = (): void => {};
  @Event onSelectRuntimeMode: (mode: string) => void = (): void => {};
  @Event onClose: () => void = (): void => {};

  @Local searchQuery: string = "";
  @Local selectedProviderFilter: string = "";
  @Local pickedEffort: string = "";

  aboutToAppear(): void {
    this.pickedEffort = this.currentEffort;
  }

  @Monitor("currentEffort")
  onEffortPropChanged(): void {
    this.pickedEffort = this.currentEffort;
  }

  private findActiveModel(): ProviderModelView | null {
    let fallback: ProviderModelView | null = null;
    for (let i = 0; i < this.providers.length; i++) {
      const p = this.providers[i];
      const matchesProvider =
        this.currentProviderInstanceId.length === 0 || p.instanceId === this.currentProviderInstanceId;
      for (let j = 0; j < p.models.length; j++) {
        const m = p.models[j];
        if (m.id === this.currentModelId) {
          if (matchesProvider) {
            return m;
          }
          if (fallback === null) {
            fallback = m;
          }
        }
      }
    }
    return fallback;
  }

  @Computed
  get activeEffortChoices(): EffortChoiceView[] {
    const active = this.findActiveModel();
    if (active === null) {
      return [];
    }
    if (active.effortChoices.length > 0) {
      return active.effortChoices;
    }
    if (active.effortOptions.length > 0) {
      const out: EffortChoiceView[] = [];
      for (let i = 0; i < active.effortOptions.length; i++) {
        const id = active.effortOptions[i];
        out.push({ id, label: id === "xhigh" ? "Extra High" : id });
      }
      return out;
    }
    return [];
  }

  private activeEffortOptionId(): string {
    const active = this.findActiveModel();
    return active !== null && active.effortOptionId.length > 0 ? active.effortOptionId : "effort";
  }

  private filteredEntries(): ModelEntry[] {
    const q = this.searchQuery.trim().toLowerCase();
    const out: ModelEntry[] = [];
    for (let i = 0; i < this.providers.length; i++) {
      const p = this.providers[i];
      if (this.selectedProviderFilter.length > 0 && p.instanceId !== this.selectedProviderFilter) {
        continue;
      }
      if (p.models.length === 0) {
        const mId = p.defaultModel.length > 0 ? p.defaultModel : "default";
        if (q.length === 0 || p.displayName.toLowerCase().includes(q) || mId.toLowerCase().includes(q)) {
          out.push({
            providerInstanceId: p.instanceId,
            providerDriver: p.driver,
            providerLabel: p.displayName,
            modelId: mId,
            modelName: mId,
            effortOptionId: "",
            effortChoices: [],
          });
        }
        continue;
      }
      for (let j = 0; j < p.models.length; j++) {
        const m: ProviderModelView = p.models[j];
        if (
          q.length === 0 ||
          m.name.toLowerCase().includes(q) ||
          m.id.toLowerCase().includes(q) ||
          p.displayName.toLowerCase().includes(q)
        ) {
          out.push({
            providerInstanceId: p.instanceId,
            providerDriver: p.driver,
            providerLabel: p.displayName,
            modelId: m.id,
            modelName: m.name,
            effortOptionId: m.effortOptionId,
            effortChoices: m.effortChoices,
          });
        }
      }
    }
    return out;
  }

  private currentDriver(): string {
    for (let i = 0; i < this.providers.length; i++) {
      if (this.providers[i].instanceId === this.currentProviderInstanceId) {
        return this.providers[i].driver;
      }
    }
    return this.providers.length > 0 ? this.providers[0].driver : "claudeAgent";
  }

  private hasEffortChoice(choices: EffortChoiceView[], id: string): boolean {
    for (let i = 0; i < choices.length; i++) {
      if (choices[i].id === id) {
        return true;
      }
    }
    return false;
  }

  @Builder
  runtimeModeButton(modeId: string) {
    Button(
      modeId === "approval-required"
        ? tr("Ask", "询问")
        : modeId === "auto-accept-edits"
          ? tr("Edits", "改文件")
          : modeId === "auto"
            ? tr("Auto", "自动")
            : tr("Full", "完全权限"),
    )
      .fontSize(11)
      .height(32)
      .padding({ left: 6, right: 6, top: 0, bottom: 0 })
      .borderRadius(10)
      .layoutWeight(1)
      .backgroundColor(this.currentRuntimeMode === modeId ? themeStore.p.primary : themeStore.p.cardAlt)
      .fontColor(
        this.currentRuntimeMode === modeId ? themeStore.p.primaryForeground : themeStore.p.foreground,
      )
      .onClick(() => {
        this.onSelectRuntimeMode(modeId);
      })
  }

  build() {
    Column({ space: 10 }) {
      // Search input
      TextInput({ placeholder: tr("Search models or providers…", "搜索模型或提供商…"), text: this.searchQuery })
        .width("100%")
        .height(40)
        .fontSize(14)
        .borderRadius(14)
        .backgroundColor(themeStore.p.inputBackground)
        .fontColor(themeStore.p.foreground)
        .placeholderColor(themeStore.p.placeholder)
        .onChange((v: string) => {
          this.searchQuery = v;
        })

      // Provider horizontal filter rail
      if (this.providers.length > 1) {
        Scroll() {
          Row({ space: 6 }) {
            Button(tr("All", "全部"))
              .fontSize(12)
              .height(30)
              .borderRadius(12)
              .backgroundColor(
                this.selectedProviderFilter.length === 0 ? themeStore.p.primary : themeStore.p.cardAlt,
              )
              .fontColor(
                this.selectedProviderFilter.length === 0
                  ? themeStore.p.primaryForeground
                  : themeStore.p.foreground,
              )
              .onClick(() => {
                this.selectedProviderFilter = "";
              })

            ForEach(
              this.providers,
              (p: ProviderInfoView) => {
                Button(p.displayName)
                  .fontSize(12)
                  .height(30)
                  .borderRadius(12)
                  .backgroundColor(
                    this.selectedProviderFilter === p.instanceId ? themeStore.p.primary : themeStore.p.cardAlt,
                  )
                  .fontColor(
                    this.selectedProviderFilter === p.instanceId
                      ? themeStore.p.primaryForeground
                      : themeStore.p.foreground,
                  )
                  .onClick(() => {
                    this.selectedProviderFilter = p.instanceId;
                  })
              },
              (p: ProviderInfoView) => `${p.instanceId}-${this.selectedProviderFilter === p.instanceId ? 1 : 0}`,
            )
          }
        }
        .scrollable(ScrollDirection.Horizontal)
        .scrollBar(BarState.Off)
        .width("100%")
      }

      // Models list
      List({ space: 6 }) {
        ForEach(
          this.filteredEntries(),
          (entry: ModelEntry) => {
            ListItem() {
              Row({ space: 10 }) {
                Column({ space: 2 }) {
                  Text(entry.modelName)
                    .fontSize(15)
                    .fontWeight(
                      entry.modelId === this.currentModelId &&
                        (this.currentProviderInstanceId.length === 0 ||
                          entry.providerInstanceId === this.currentProviderInstanceId)
                        ? FontWeight.Bold
                        : FontWeight.Normal,
                    )
                    .fontColor(themeStore.p.foreground)
                    .maxLines(1)
                    .textOverflow({ overflow: TextOverflow.Ellipsis })
                  Text(`${entry.providerLabel} · ${entry.modelId}`)
                    .fontSize(12)
                    .fontColor(themeStore.p.muted)
                    .maxLines(1)
                    .textOverflow({ overflow: TextOverflow.Ellipsis })
                }
                .alignItems(HorizontalAlign.Start)
                .layoutWeight(1)

                if (
                  entry.modelId === this.currentModelId &&
                  (this.currentProviderInstanceId.length === 0 ||
                    entry.providerInstanceId === this.currentProviderInstanceId)
                ) {
                  Text("✓")
                    .fontSize(16)
                    .fontWeight(FontWeight.Bold)
                    .fontColor(themeStore.p.primary)
                }
              }
              .width("100%")
              .padding({ left: 14, right: 14, top: 10, bottom: 10 })
              .borderRadius(14)
              .backgroundColor(
                entry.modelId === this.currentModelId &&
                  (this.currentProviderInstanceId.length === 0 ||
                    entry.providerInstanceId === this.currentProviderInstanceId)
                  ? themeStore.p.threadSelected
                  : themeStore.p.groupedCard,
              )
              .onClick(() => {
                const eff =
                  this.pickedEffort.length > 0 && this.hasEffortChoice(entry.effortChoices, this.pickedEffort)
                    ? this.pickedEffort
                    : undefined;
                this.onSelectModel({
                  provider: entry.providerDriver,
                  providerInstanceId: entry.providerInstanceId,
                  model: entry.modelId,
                  effort: eff,
                  effortOptionId: entry.effortOptionId.length > 0 ? entry.effortOptionId : undefined,
                });
                this.onClose();
              })
            }
          },
          (entry: ModelEntry) =>
            `${entry.providerInstanceId}:${entry.modelId}:${entry.modelId === this.currentModelId && (this.currentProviderInstanceId.length === 0 || entry.providerInstanceId === this.currentProviderInstanceId) ? 1 : 0}`,
        )
      }
      .layoutWeight(1)
      .width("100%")

      // Pinned bottom options: Dynamic Reasoning Effort (from server model capabilities) + Permissions
      Column({ space: 10 }) {
        if (this.activeEffortChoices.length > 0) {
          Column({ space: 6 }) {
            Text(tr("REASONING EFFORT", "推理强度"))
              .fontSize(11)
              .fontWeight(FontWeight.Bold)
              .fontColor(themeStore.p.muted)
              .width("100%")
            Scroll() {
              Row({ space: 6 }) {
                ForEach(
                  this.activeEffortChoices,
                  (choice: EffortChoiceView) => {
                    Button(localizeEffortChoice(choice.id, choice.label))
                      .fontSize(12)
                      .height(32)
                      .padding({ left: 12, right: 12, top: 0, bottom: 0 })
                      .borderRadius(10)
                      .backgroundColor(
                        this.pickedEffort === choice.id ? themeStore.p.primary : themeStore.p.cardAlt,
                      )
                      .fontColor(
                        this.pickedEffort === choice.id
                          ? themeStore.p.primaryForeground
                          : themeStore.p.foreground,
                      )
                      .onClick(() => {
                        this.pickedEffort = this.pickedEffort === choice.id ? "" : choice.id;
                        if (this.currentModelId.length > 0) {
                          this.onSelectModel({
                            provider: this.currentDriver(),
                            providerInstanceId:
                              this.currentProviderInstanceId.length > 0 ? this.currentProviderInstanceId : undefined,
                            model: this.currentModelId,
                            effort: this.pickedEffort.length > 0 ? this.pickedEffort : undefined,
                            effortOptionId: this.activeEffortOptionId(),
                          });
                        }
                      })
                  },
                  (choice: EffortChoiceView) =>
                    `${choice.id}-${choice.label}-${this.pickedEffort === choice.id ? 1 : 0}-${activeLanguage()}`,
                )
              }
            }
            .scrollable(ScrollDirection.Horizontal)
            .scrollBar(BarState.Off)
            .width("100%")
          }
          .width("100%")
        }

        Column({ space: 6 }) {
          Text(tr("PERMISSIONS", "执行权限"))
            .fontSize(11)
            .fontWeight(FontWeight.Bold)
            .fontColor(themeStore.p.muted)
            .width("100%")
          Row({ space: 6 }) {
            this.runtimeModeButton("approval-required")
            this.runtimeModeButton("auto-accept-edits")
            this.runtimeModeButton("auto")
            this.runtimeModeButton("full-access")
          }
          .width("100%")
        }
        .width("100%")
      }
      .width("100%")
      .padding(12)
      .borderRadius(16)
      .backgroundColor(themeStore.p.groupedCard)
      .border({ width: 1, color: themeStore.p.borderSubtle })
    }
    .width("100%")
    .layoutWeight(1)
    .padding({ left: 16, right: 16, top: 10, bottom: 16 })
    .backgroundColor(themeStore.p.screen)
  }
}
