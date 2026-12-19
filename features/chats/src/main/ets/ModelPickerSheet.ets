/**
 * Official Model & Permissions Picker Sheet (`apps/mobile-nitro/src/features/modelPicker/ModelPicker.tsx`).
 *
 * Features:
 *  - Dynamic server-advertised reasoning effort choices (zero hardcoded effort list)
 *  - Star / Favorite models with dedicated Favorites rail tab (auto-selected when favorites exist)
 *  - Hide / Unhide unneeded models via Manage mode, Hidden filter chip, and inline eye toggles
 *  - Full cross-provider search (reveals matching hidden models so none can be permanently lost)
 *  - Client-side persistence in `preferencesStore` + native HarmonyOS haptic feedback
 */

import {
  activeLanguage,
  hapticsManager,
  localizeEffortChoice,
  preferencesStore,
  themeStore,
  tr,
  type EffortChoiceView,
  type ModelSelectionInput,
  type ProviderInfoView,
  type ProviderModelView,
} from "t3runtime";
import { T3Icon } from "uikit";

const FILTER_ALL: string = "";
const FILTER_FAVORITES: string = "__favorites__";
const FILTER_HIDDEN: string = "__hidden__";

interface ModelEntry {
  readonly key: string;
  readonly providerInstanceId: string;
  readonly providerDriver: string;
  readonly providerLabel: string;
  readonly modelId: string;
  readonly modelName: string;
  readonly effortOptionId: string;
  readonly effortChoices: EffortChoiceView[];
  readonly isSelected: boolean;
  readonly isFavorite: boolean;
  readonly isHidden: boolean;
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
  @Local selectedFilter: string = FILTER_ALL;
  @Local manageMode: boolean = false;
  @Local pickedEffort: string = "";

  aboutToAppear(): void {
    this.pickedEffort = this.currentEffort;
    // Mirror official ModelPicker.tsx: open directly on Favorites when at least one visible favorite exists.
    if (this.countVisibleFavorites() > 0) {
      this.selectedFilter = FILTER_FAVORITES;
    } else {
      this.selectedFilter = FILTER_ALL;
    }
  }

  @Monitor("currentEffort")
  onEffortPropChanged(): void {
    this.pickedEffort = this.currentEffort;
  }

  private starAccentColor(): string {
    return themeStore.appearance === "dark" ? "#FBBF24" : "#D97706";
  }

  private starTintBg(): string {
    return themeStore.appearance === "dark" ? "#2E2410" : "#FEF3C7";
  }

  private isModelSelected(providerInstanceId: string, modelId: string): boolean {
    return (
      modelId === this.currentModelId &&
      (this.currentProviderInstanceId.length === 0 || providerInstanceId === this.currentProviderInstanceId)
    );
  }

  private buildAllEntries(): ModelEntry[] {
    const out: ModelEntry[] = [];
    for (let i = 0; i < this.providers.length; i++) {
      const p = this.providers[i];
      if (p.models.length === 0) {
        const mId = p.defaultModel.length > 0 ? p.defaultModel : "default";
        const key = `${p.instanceId}:${mId}`;
        out.push({
          key,
          providerInstanceId: p.instanceId,
          providerDriver: p.driver,
          providerLabel: p.displayName,
          modelId: mId,
          modelName: mId,
          effortOptionId: "",
          effortChoices: [],
          isSelected: this.isModelSelected(p.instanceId, mId),
          isFavorite: preferencesStore.isModelFavorite(key),
          isHidden: preferencesStore.isModelHidden(key),
        });
        continue;
      }
      for (let j = 0; j < p.models.length; j++) {
        const m: ProviderModelView = p.models[j];
        const key = `${p.instanceId}:${m.id}`;
        out.push({
          key,
          providerInstanceId: p.instanceId,
          providerDriver: p.driver,
          providerLabel: p.displayName,
          modelId: m.id,
          modelName: m.name,
          effortOptionId: m.effortOptionId,
          effortChoices: m.effortChoices,
          isSelected: this.isModelSelected(p.instanceId, m.id),
          isFavorite: preferencesStore.isModelFavorite(key),
          isHidden: preferencesStore.isModelHidden(key),
        });
      }
    }
    return out;
  }

  private countVisibleFavorites(): number {
    const all = this.buildAllEntries();
    let count = 0;
    for (let i = 0; i < all.length; i++) {
      if (all[i].isFavorite && (!all[i].isHidden || all[i].isSelected)) {
        count++;
      }
    }
    return count;
  }

  private countHiddenModels(): number {
    const all = this.buildAllEntries();
    let count = 0;
    for (let i = 0; i < all.length; i++) {
      if (all[i].isHidden) {
        count++;
      }
    }
    return count;
  }

  private countHiddenInScope(): number {
    const all = this.buildAllEntries();
    let count = 0;
    for (let i = 0; i < all.length; i++) {
      const e = all[i];
      if (!e.isHidden) {
        continue;
      }
      if (
        this.selectedFilter === FILTER_ALL ||
        (this.selectedFilter === FILTER_FAVORITES && e.isFavorite) ||
        e.providerInstanceId === this.selectedFilter
      ) {
        count++;
      }
    }
    return count;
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
    const all = this.buildAllEntries();
    const q = this.searchQuery.trim().toLowerCase();
    const searching = q.length > 0;
    const matched: ModelEntry[] = [];

    for (let i = 0; i < all.length; i++) {
      const e = all[i];
      if (searching) {
        const matchesQuery =
          e.modelName.toLowerCase().includes(q) ||
          e.modelId.toLowerCase().includes(q) ||
          e.providerLabel.toLowerCase().includes(q);
        if (!matchesQuery) {
          continue;
        }
        if (this.selectedFilter === FILTER_HIDDEN && !e.isHidden) {
          continue;
        }
        matched.push(e);
        continue;
      }

      if (this.selectedFilter === FILTER_HIDDEN) {
        if (e.isHidden) {
          matched.push(e);
        }
        continue;
      }

      if (this.selectedFilter === FILTER_FAVORITES) {
        if (!e.isFavorite) {
          continue;
        }
        if (e.isHidden && !this.manageMode && !e.isSelected) {
          continue;
        }
        matched.push(e);
        continue;
      }

      if (this.selectedFilter.length > 0 && e.providerInstanceId !== this.selectedFilter) {
        continue;
      }

      if (e.isHidden && !this.manageMode && !e.isSelected) {
        continue;
      }
      matched.push(e);
    }

    // Keep row positions stable while toggling Hide/Star in Manage or Hidden views.
    if (this.manageMode || this.selectedFilter === FILTER_HIDDEN || this.selectedFilter === FILTER_FAVORITES) {
      return matched;
    }

    // Otherwise float favorited models to the top while preserving server order.
    const favs: ModelEntry[] = [];
    const rest: ModelEntry[] = [];
    for (let i = 0; i < matched.length; i++) {
      if (matched[i].isFavorite) {
        favs.push(matched[i]);
      } else {
        rest.push(matched[i]);
      }
    }
    return favs.concat(rest);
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

  private selectEntry(entry: ModelEntry): void {
    hapticsManager.impact();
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
        hapticsManager.selection();
        this.onSelectRuntimeMode(modeId);
      })
  }

  @Builder
  filterChip(filterId: string, label: string, count: number, iconName: "none" | "star" | "eye_off") {
    Row({ space: 5 }) {
      if (iconName === "star") {
        T3Icon({
          name: this.selectedFilter === filterId || count > 0 ? "star_filled" : "star",
          iconSize: 13,
          color:
            this.selectedFilter === filterId
              ? themeStore.p.primaryForeground
              : count > 0
                ? this.starAccentColor()
                : themeStore.p.muted,
        })
      } else if (iconName === "eye_off") {
        T3Icon({
          name: "eye_off",
          iconSize: 13,
          color:
            this.selectedFilter === filterId
              ? themeStore.p.primaryForeground
              : themeStore.p.muted,
        })
      }

      Text(label)
        .fontSize(12)
        .fontWeight(this.selectedFilter === filterId ? FontWeight.Medium : FontWeight.Normal)
        .fontColor(
          this.selectedFilter === filterId ? themeStore.p.primaryForeground : themeStore.p.foreground,
        )
        .maxLines(1)

      if (count > 0) {
        Text(`${count}`)
          .fontSize(11)
          .fontColor(
            this.selectedFilter === filterId
              ? themeStore.p.primaryForeground
              : themeStore.p.muted,
          )
          .opacity(this.selectedFilter === filterId ? 0.85 : 1)
      }
    }
    .height(30)
    .padding({ left: 11, right: 11 })
    .borderRadius(12)
    .backgroundColor(this.selectedFilter === filterId ? themeStore.p.primary : themeStore.p.cardAlt)
    .alignItems(VerticalAlign.Center)
    .onClick(() => {
      hapticsManager.selection();
      this.selectedFilter = filterId;
    })
  }

  build() {
    Column({ space: 10 }) {
      // Search bar + Manage toggle
      Row({ space: 8 }) {
        Row({ space: 8 }) {
          T3Icon({
            name: "search",
            iconSize: 16,
            color: themeStore.p.muted,
          })
          TextInput({
            placeholder: tr("Search models or providers…", "搜索模型或提供商…"),
            text: this.searchQuery,
          })
            .layoutWeight(1)
            .height(38)
            .fontSize(14)
            .padding({ left: 0, right: 0, top: 0, bottom: 0 })
            .backgroundColor(Color.Transparent)
            .fontColor(themeStore.p.foreground)
            .placeholderColor(themeStore.p.placeholder)
            .onChange((v: string) => {
              this.searchQuery = v;
            })
          if (this.searchQuery.length > 0) {
            Row() {
              T3Icon({
                name: "x",
                iconSize: 15,
                color: themeStore.p.muted,
              })
            }
            .width(26)
            .height(26)
            .justifyContent(FlexAlign.Center)
            .alignItems(VerticalAlign.Center)
            .borderRadius(13)
            .backgroundColor(themeStore.p.cardAlt)
            .onClick(() => {
              hapticsManager.tap();
              this.searchQuery = "";
            })
          }
        }
        .layoutWeight(1)
        .height(40)
        .padding({ left: 12, right: 8 })
        .borderRadius(14)
        .backgroundColor(themeStore.p.inputBackground)
        .border({ width: 1, color: themeStore.p.borderSubtle })
        .alignItems(VerticalAlign.Center)

        Row({ space: 5 }) {
          T3Icon({
            name: this.manageMode ? "check" : "eye_off",
            iconSize: 15,
            color: this.manageMode ? themeStore.p.primaryForeground : themeStore.p.foreground,
          })
          Text(this.manageMode ? tr("Done", "完成") : tr("Manage", "管理"))
            .fontSize(12)
            .fontWeight(FontWeight.Medium)
            .fontColor(this.manageMode ? themeStore.p.primaryForeground : themeStore.p.foreground)
            .maxLines(1)
        }
        .height(40)
        .padding({ left: 11, right: 12 })
        .borderRadius(14)
        .backgroundColor(this.manageMode ? themeStore.p.primary : themeStore.p.cardAlt)
        .border({
          width: 1,
          color: this.manageMode ? themeStore.p.primary : themeStore.p.borderSubtle,
        })
        .alignItems(VerticalAlign.Center)
        .onClick(() => {
          hapticsManager.selection();
          this.manageMode = !this.manageMode;
        })
      }
      .width("100%")
      .alignItems(VerticalAlign.Center)

      // Horizontal filter rail: Favorites / All / Providers / Hidden
      Scroll() {
        Row({ space: 6 }) {
          this.filterChip(
            FILTER_FAVORITES,
            tr("Favorites", "收藏"),
            this.countVisibleFavorites(),
            "star",
          )
          this.filterChip(FILTER_ALL, tr("All", "全部"), 0, "none")

          if (this.providers.length > 1) {
            ForEach(
              this.providers,
              (p: ProviderInfoView) => {
                this.filterChip(p.instanceId, p.displayName, 0, "none")
              },
              (p: ProviderInfoView) =>
                `${p.instanceId}-${this.selectedFilter === p.instanceId ? 1 : 0}-${activeLanguage()}`,
            )
          }

          if (this.countHiddenModels() > 0 && !this.manageMode) {
            this.filterChip(
              FILTER_HIDDEN,
              tr("Hidden", "已隐藏"),
              this.countHiddenModels(),
              "eye_off",
            )
          }
        }
      }
      .scrollable(ScrollDirection.Horizontal)
      .scrollBar(BarState.Off)
      .width("100%")

      // Contextual banner for Manage / Hidden views
      if (this.manageMode || this.selectedFilter === FILTER_HIDDEN) {
        Row({ space: 8 }) {
          Text(
            this.manageMode
              ? tr("Tap star to favorite, eye to hide or restore", "点击星号收藏，点击眼睛隐藏或恢复模型")
              : tr(
                  `${this.countHiddenModels()} hidden model(s). Tap eye to restore.`,
                  `已隐藏 ${this.countHiddenModels()} 个模型，点击眼睛恢复显示`,
                ),
          )
            .fontSize(12)
            .fontColor(themeStore.p.muted)
            .layoutWeight(1)
            .maxLines(2)

          if (this.countHiddenModels() > 0) {
            Button(tr("Show all", "恢复全部"))
              .fontSize(11)
              .height(26)
              .padding({ left: 10, right: 10, top: 0, bottom: 0 })
              .borderRadius(8)
              .backgroundColor(themeStore.p.secondaryFill)
              .fontColor(themeStore.p.secondaryFillForeground)
              .onClick(() => {
                hapticsManager.selection();
                preferencesStore.unhideAllModels();
                if (this.selectedFilter === FILTER_HIDDEN) {
                  this.selectedFilter = FILTER_ALL;
                }
              })
          }
        }
        .width("100%")
        .padding({ left: 12, right: 10, top: 8, bottom: 8 })
        .borderRadius(12)
        .backgroundColor(themeStore.p.cardAlt)
        .alignItems(VerticalAlign.Center)
      }

      // Models list or contextual empty state
      if (this.filteredEntries().length === 0) {
        Column({ space: 10 }) {
          T3Icon({
            name:
              this.searchQuery.trim().length > 0
                ? "search"
                : this.selectedFilter === FILTER_FAVORITES
                  ? "star"
                  : "eye_off",
            iconSize: 28,
            color: themeStore.p.muted,
          })
          Text(
            this.searchQuery.trim().length > 0
              ? tr("No matching models", "未找到匹配的模型")
              : this.selectedFilter === FILTER_FAVORITES
                ? tr("No favorite models yet", "还没有收藏的模型")
                : this.selectedFilter === FILTER_HIDDEN
                  ? tr("No hidden models", "没有已隐藏的模型")
                  : this.countHiddenInScope() > 0
                    ? tr("All models here are hidden", "当前列表的模型已全部隐藏")
                    : tr("No available models", "暂无可用模型"),
          )
            .fontSize(14)
            .fontWeight(FontWeight.Medium)
            .fontColor(themeStore.p.foreground)

          if (this.searchQuery.trim().length === 0 && this.selectedFilter === FILTER_FAVORITES) {
            Text(tr("Tap the star on any model to pin it here.", "点击任意模型右侧的星号即可收藏到此处"))
              .fontSize(12)
              .fontColor(themeStore.p.muted)
              .textAlign(TextAlign.Center)
            Button(tr("Browse all models", "浏览全部模型"))
              .fontSize(12)
              .height(32)
              .padding({ left: 14, right: 14, top: 0, bottom: 0 })
              .borderRadius(10)
              .backgroundColor(themeStore.p.cardAlt)
              .fontColor(themeStore.p.foreground)
              .onClick(() => {
                hapticsManager.selection();
                this.selectedFilter = FILTER_ALL;
              })
          } else if (this.searchQuery.trim().length === 0 && this.countHiddenInScope() > 0) {
            Button(tr("Manage hidden models", "管理已隐藏模型"))
              .fontSize(12)
              .height(32)
              .padding({ left: 14, right: 14, top: 0, bottom: 0 })
              .borderRadius(10)
              .backgroundColor(themeStore.p.cardAlt)
              .fontColor(themeStore.p.foreground)
              .onClick(() => {
                hapticsManager.selection();
                this.manageMode = true;
              })
          }
        }
        .width("100%")
        .layoutWeight(1)
        .justifyContent(FlexAlign.Center)
        .alignItems(HorizontalAlign.Center)
        .padding({ left: 24, right: 24 })
      } else {
        List({ space: 6 }) {
          ForEach(
            this.filteredEntries(),
            (entry: ModelEntry) => {
              ListItem() {
                Row({ space: 6 }) {
                  // Left content column owns selection click so tapping Star/Eye never accidentally closes the sheet.
                  Column({ space: 2 }) {
                    Row({ space: 6 }) {
                      Text(entry.modelName)
                        .fontSize(15)
                        .fontWeight(entry.isSelected ? FontWeight.Bold : FontWeight.Normal)
                        .fontColor(themeStore.p.foreground)
                        .maxLines(1)
                        .textOverflow({ overflow: TextOverflow.Ellipsis })
                        .layoutWeight(1)
                        .constraintSize({ maxWidth: "100%" })

                      if (entry.isHidden) {
                        Text(tr("Hidden", "已隐藏"))
                          .fontSize(10)
                          .fontWeight(FontWeight.Medium)
                          .fontColor(themeStore.p.muted)
                          .padding({ left: 6, right: 6, top: 2, bottom: 2 })
                          .borderRadius(6)
                          .backgroundColor(themeStore.p.cardAlt)
                      } else if (entry.isSelected && this.manageMode) {
                        Text(tr("Active", "使用中"))
                          .fontSize(10)
                          .fontWeight(FontWeight.Medium)
                          .fontColor(themeStore.p.primary)
                          .padding({ left: 6, right: 6, top: 2, bottom: 2 })
                          .borderRadius(6)
                          .backgroundColor(themeStore.p.cardAlt)
                      }
                    }
                    .width("100%")
                    .alignItems(VerticalAlign.Center)

                    Text(`${entry.providerLabel} · ${entry.modelId}`)
                      .fontSize(12)
                      .fontColor(themeStore.p.muted)
                      .maxLines(1)
                      .textOverflow({ overflow: TextOverflow.Ellipsis })
                  }
                  .alignItems(HorizontalAlign.Start)
                  .layoutWeight(1)
                  .opacity(entry.isHidden ? 0.5 : 1)
                  .padding({ top: 4, bottom: 4 })
                  .onClick(() => {
                    this.selectEntry(entry);
                  })

                  if (entry.isSelected && !this.manageMode) {
                    Row() {
                      T3Icon({
                        name: "check",
                        iconSize: 16,
                        color: themeStore.p.primary,
                      })
                    }
                    .width(24)
                    .height(34)
                    .justifyContent(FlexAlign.Center)
                    .alignItems(VerticalAlign.Center)
                  }

                  // Favorite star toggle (always available, matches official T3 Code)
                  Row() {
                    T3Icon({
                      name: entry.isFavorite ? "star_filled" : "star",
                      iconSize: 17,
                      color: entry.isFavorite ? this.starAccentColor() : themeStore.p.muted,
                    })
                  }
                  .width(34)
                  .height(34)
                  .justifyContent(FlexAlign.Center)
                  .alignItems(VerticalAlign.Center)
                  .borderRadius(10)
                  .backgroundColor(entry.isFavorite ? this.starTintBg() : Color.Transparent)
                  .onClick(() => {
                    hapticsManager.selection();
                    preferencesStore.toggleModelFavorite(entry.key);
                  })

                  // Hide / Unhide toggle (shown in Manage mode, Hidden tab, or on matched hidden rows in search)
                  if (this.manageMode || entry.isHidden || this.selectedFilter === FILTER_HIDDEN) {
                    Row() {
                      T3Icon({
                        name: entry.isHidden ? "eye_off" : "eye",
                        iconSize: 17,
                        color: entry.isHidden ? themeStore.p.primary : themeStore.p.muted,
                      })
                    }
                    .width(34)
                    .height(34)
                    .justifyContent(FlexAlign.Center)
                    .alignItems(VerticalAlign.Center)
                    .borderRadius(10)
                    .backgroundColor(entry.isHidden ? themeStore.p.cardAlt : Color.Transparent)
                    .onClick(() => {
                      hapticsManager.selection();
                      preferencesStore.toggleModelHidden(entry.key);
                    })
                  }
                }
                .width("100%")
                .padding({ left: 14, right: 8, top: 6, bottom: 6 })
                .borderRadius(14)
                .backgroundColor(
                  entry.isSelected ? themeStore.p.threadSelected : themeStore.p.groupedCard,
                )
                .alignItems(VerticalAlign.Center)
              }
            },
            (entry: ModelEntry) =>
              `${entry.key}:${entry.isSelected ? 1 : 0}:${entry.isFavorite ? 1 : 0}:${entry.isHidden ? 1 : 0}:${this.manageMode ? 1 : 0}:${this.selectedFilter === FILTER_HIDDEN ? 1 : 0}:${activeLanguage()}`,
          )
        }
        .layoutWeight(1)
        .width("100%")
        .scrollBar(BarState.Auto)
        .edgeEffect(EdgeEffect.Spring)
      }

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
                        hapticsManager.selection();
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
