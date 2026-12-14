/**
 * Official Model & Permissions Picker Sheet (`apps/mobile-nitro/src/features/modelPicker/ModelPicker.tsx`).
 *
 * Lets the user search across all configured providers & models, switch active model, adjust reasoning
 * effort (`low` / `medium` / `high` / `xhigh`), and switch runtime permission mode (`Supervised` /
 * `Auto edits` / `Auto` / `Full access`).
 */

import {
  themeStore,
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
  readonly effortOptions: string[];
}

interface RuntimeModeItem {
  readonly id: string;
  readonly label: string;
}

const RUNTIME_MODES: RuntimeModeItem[] = [
  { id: "approval-required", label: "Supervised" },
  { id: "auto-accept-edits", label: "Auto edits" },
  { id: "auto", label: "Auto" },
  { id: "full-access", label: "Full access" },
];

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
            effortOptions: [],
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
            effortOptions: m.effortOptions,
          });
        }
      }
    }
    return out;
  }

  private activeEffortOptions(): string[] {
    for (let i = 0; i < this.providers.length; i++) {
      const p = this.providers[i];
      for (let j = 0; j < p.models.length; j++) {
        const m = p.models[j];
        if (m.id === this.currentModelId && m.effortOptions.length > 0) {
          return m.effortOptions;
        }
      }
    }
    return ["low", "medium", "high"];
  }

  private currentDriver(): string {
    for (let i = 0; i < this.providers.length; i++) {
      if (this.providers[i].instanceId === this.currentProviderInstanceId) {
        return this.providers[i].driver;
      }
    }
    return this.providers.length > 0 ? this.providers[0].driver : "claudeAgent";
  }

  build() {
    Column({ space: 10 }) {
      // Search input
      TextInput({ placeholder: "Search models or providers…", text: this.searchQuery })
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
            Button("All")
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

            ForEach(this.providers, (p: ProviderInfoView) => {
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
            }, (p: ProviderInfoView) => `${p.instanceId}-${this.selectedProviderFilter === p.instanceId ? 1 : 0}`)
          }
        }
        .scrollable(ScrollDirection.Horizontal)
        .scrollBar(BarState.Off)
        .width("100%")
      }

      // Models list
      List({ space: 6 }) {
        ForEach(this.filteredEntries(), (entry: ModelEntry) => {
          ListItem() {
            Row({ space: 10 }) {
              Column({ space: 2 }) {
                Text(entry.modelName)
                  .fontSize(15)
                  .fontWeight(entry.modelId === this.currentModelId ? FontWeight.Bold : FontWeight.Normal)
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

              if (entry.modelId === this.currentModelId) {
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
              entry.modelId === this.currentModelId ? themeStore.p.threadSelected : themeStore.p.groupedCard,
            )
            .onClick(() => {
              const eff =
                this.pickedEffort.length > 0 &&
                (entry.effortOptions.length === 0 || entry.effortOptions.includes(this.pickedEffort))
                  ? this.pickedEffort
                  : undefined;
              this.onSelectModel({
                provider: entry.providerDriver,
                providerInstanceId: entry.providerInstanceId,
                model: entry.modelId,
                effort: eff,
              });
              this.onClose();
            })
          }
        }, (entry: ModelEntry) => `${entry.providerInstanceId}:${entry.modelId}:${entry.modelId === this.currentModelId ? 1 : 0}`)
      }
      .layoutWeight(1)
      .width("100%")

      // Pinned bottom options: Reasoning effort + Permissions
      Column({ space: 10 }) {
        Column({ space: 6 }) {
          Text("REASONING EFFORT")
            .fontSize(11)
            .fontWeight(FontWeight.Bold)
            .fontColor(themeStore.p.muted)
            .width("100%")
          Row({ space: 6 }) {
            ForEach(this.activeEffortOptions(), (lvl: string) => {
              Button(lvl)
                .fontSize(12)
                .height(30)
                .borderRadius(10)
                .layoutWeight(1)
                .backgroundColor(this.pickedEffort === lvl ? themeStore.p.primary : themeStore.p.cardAlt)
                .fontColor(
                  this.pickedEffort === lvl ? themeStore.p.primaryForeground : themeStore.p.foreground,
                )
                .onClick(() => {
                  this.pickedEffort = this.pickedEffort === lvl ? "" : lvl;
                  if (this.currentModelId.length > 0) {
                    this.onSelectModel({
                      provider: this.currentDriver(),
                      providerInstanceId:
                        this.currentProviderInstanceId.length > 0 ? this.currentProviderInstanceId : undefined,
                      model: this.currentModelId,
                      effort: this.pickedEffort.length > 0 ? this.pickedEffort : undefined,
                    });
                  }
                })
            }, (lvl: string) => `${lvl}-${this.pickedEffort === lvl ? 1 : 0}`)
          }
          .width("100%")
        }
        .width("100%")

        Column({ space: 6 }) {
          Text("PERMISSIONS")
            .fontSize(11)
            .fontWeight(FontWeight.Bold)
            .fontColor(themeStore.p.muted)
            .width("100%")
          Row({ space: 6 }) {
            ForEach(RUNTIME_MODES, (rm: RuntimeModeItem) => {
              Button(rm.label)
                .fontSize(11)
                .height(32)
                .padding({ left: 6, right: 6, top: 0, bottom: 0 })
                .borderRadius(10)
                .layoutWeight(1)
                .backgroundColor(
                  this.currentRuntimeMode === rm.id ? themeStore.p.primary : themeStore.p.cardAlt,
                )
                .fontColor(
                  this.currentRuntimeMode === rm.id ? themeStore.p.primaryForeground : themeStore.p.foreground,
                )
                .onClick(() => {
                  this.onSelectRuntimeMode(rm.id);
                })
            }, (rm: RuntimeModeItem) => `${rm.id}-${this.currentRuntimeMode === rm.id ? 1 : 0}`)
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
