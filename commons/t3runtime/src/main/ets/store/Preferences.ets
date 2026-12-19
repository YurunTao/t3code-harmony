/**
 * Full client-side Preferences Store (`preferencesStore` singleton).
 *
 * Mirrors every client preference in `apps/mobile-nitro` + `packages/contracts/src/settings.ts`
 * (`ClientSettingsSchema`), persists automatically to the HarmonyOS sandbox via `T3Runtime`,
 * and pushes theme/typography changes directly into `themeStore`.
 */

import { T3Runtime } from "../../js/t3runtime.js";
import { themeStore, type ColorSchemePreference } from "./Theme.ets";

export type NavTabId = "chats" | "prs" | "issues" | "usage";
export type ProjectGroupingMode = "repository" | "repository_path" | "separate";
export type TimestampFormatPref = "locale" | "12-hour" | "24-hour";
export type ToolCallVisibilityPref = "showAll" | "hideSuccessful" | "hideAll" | "zen";
export type UiFontId = "system" | "dm-sans";
export type MonoFontId = "system" | "meslo";
export type DiffColorSchemePref = "red-green" | "blue-orange";
export type DiffLayoutPref = "stacked" | "split";
export type FollowUpBehaviorPref = "steer" | "queue";
export type EffortDisplayPref = "label" | "bars";
export type ChatWidthPref = "comfortable" | "wide" | "full";
export type ComposerEnterBehaviorPref = "send" | "newline";
export type NotificationModePref = "off" | "notifications" | "sound" | "notifications-and-sound";
export type ReadAloudModePref = "off" | "manual" | "auto";

export const DEFAULT_NAV_TAB_ORDER: readonly NavTabId[] = ["chats", "prs", "issues", "usage"];

@ObservedV2
export class PreferencesStore {
  @Trace loaded: boolean = false;

  // ---- General ----
  @Trace language: string = "system";
  @Trace projectGroupingMode: ProjectGroupingMode = "repository";
  @Trace workingShelfEnabled: boolean = true;
  @Trace useLastProjectForNewThreads: boolean = true;
  @Trace lastProjectId: string = "";
  @Trace confirmThreadDelete: boolean = true;
  @Trace confirmThreadArchive: boolean = false;
  @Trace confirmTerminalClose: boolean = true;
  @Trace timestampFormat: TimestampFormatPref = "locale";

  // ---- Appearance ----
  @Trace themePreference: ColorSchemePreference = "system";
  @Trace lightThemeId: string = "t3-code";
  @Trace darkThemeId: string = "t3-code";
  @Trace toolCallVisibility: ToolCallVisibilityPref = "showAll";
  @Trace baseFontSize: number = 15;
  @Trace uiFontId: UiFontId = "system";
  @Trace monoFontId: MonoFontId = "system";
  @Trace customCodeFontSize: number = 0; // 0 = auto (base - 2)
  @Trace codeWordBreak: boolean = true;
  @Trace diffColorScheme: DiffColorSchemePref = "red-green";
  @Trace diffLayout: DiffLayoutPref = "stacked";
  @Trace diffIgnoreWhitespace: boolean = true;
  @Trace customTerminalFontSize: number = 0; // 0 = auto (12)
  @Trace usageLimitsShowUsed: boolean = false;
  @Trace mathRenderingEnabled: boolean = false;

  // ---- Thread rows ----
  @Trace threadRowUniformHeight: boolean = false;
  @Trace threadRowCompact: boolean = false;
  @Trace showRowMonogram: boolean = true;
  @Trace showRowBranch: boolean = true;
  @Trace showRowModel: boolean = true;
  @Trace showRowPr: boolean = true;
  @Trace showRowTime: boolean = true;

  // ---- Navigation tabs ----
  @Trace navigationTabOrder: NavTabId[] = ["chats", "prs", "issues", "usage"];
  @Trace hiddenNavigationTabs: NavTabId[] = [];

  // ---- Chat ----
  @Trace followUpBehavior: FollowUpBehaviorPref = "steer";
  @Trace resizeImageAttachments: boolean = true;
  @Trace streamingHapticsEnabled: boolean = true;
  @Trace effortDisplay: EffortDisplayPref = "label";
  @Trace showSkillsInSlashMenu: boolean = true;
  @Trace chatWidth: ChatWidthPref = "comfortable";

  // ---- Keyboard ----
  @Trace composerEnterBehavior: ComposerEnterBehaviorPref = "send";

  // ---- Notifications ----
  @Trace deviceNotificationsEnabled: boolean = false;
  @Trace notificationsOnlyWhenNeeded: boolean = false;
  @Trace liveActivitiesEnabled: boolean = false;
  @Trace notificationMode: NotificationModePref = "notifications";
  @Trace inAppNotificationsEnabled: boolean = true;

  // ---- Voice ----
  @Trace speechLanguage: string = "auto";
  @Trace speechTranslateToEnglish: boolean = false;
  @Trace speechSilenceFiltering: boolean = true;
  @Trace speechStreaming: boolean = true;
  @Trace speechRemoveFillerWords: boolean = true;
  @Trace readAloudMode: ReadAloudModePref = "off";
  @Trace speechCustomWords: string = "";

  // ---- Model Picker ----
  @Trace favoriteModels: string[] = [];
  @Trace hiddenModels: string[] = [];

  // ---- Labs (Client) ----
  @Trace labsWarningAccepted: boolean = false;
  @Trace boringSidebarEnabled: boolean = true;

  private runtime: T3Runtime | null = null;

  bind(runtime: T3Runtime): void {
    this.runtime = runtime;
    runtime
      .loadClientPreferencesJson()
      .then((raw: string | null) => {
        if (raw !== null && raw.length > 0) {
          this.hydrateFromJson(raw);
        }
        this.syncThemeStore();
        this.loaded = true;
      })
      .catch(() => {
        this.syncThemeStore();
        this.loaded = true;
      });
  }

  private syncThemeStore(): void {
    themeStore.setPreference(this.themePreference);
    themeStore.setLightThemeId(this.lightThemeId);
    themeStore.setDarkThemeId(this.darkThemeId);
    themeStore.setBaseFontSize(this.baseFontSize);
    themeStore.setCustomCodeFontSize(this.customCodeFontSize);
    themeStore.setCustomTerminalFontSize(this.customTerminalFontSize);
  }

  persist(): void {
    this.syncThemeStore();
    if (this.runtime === null) {
      return;
    }
    const payload: Record<string, Object> = {};
    payload["language"] = this.language;
    payload["projectGroupingMode"] = this.projectGroupingMode;
    payload["workingShelfEnabled"] = this.workingShelfEnabled;
    payload["useLastProjectForNewThreads"] = this.useLastProjectForNewThreads;
    payload["lastProjectId"] = this.lastProjectId;
    payload["confirmThreadDelete"] = this.confirmThreadDelete;
    payload["confirmThreadArchive"] = this.confirmThreadArchive;
    payload["confirmTerminalClose"] = this.confirmTerminalClose;
    payload["timestampFormat"] = this.timestampFormat;

    payload["themePreference"] = this.themePreference;
    payload["lightThemeId"] = this.lightThemeId;
    payload["darkThemeId"] = this.darkThemeId;
    payload["toolCallVisibility"] = this.toolCallVisibility;
    payload["baseFontSize"] = this.baseFontSize;
    payload["uiFontId"] = this.uiFontId;
    payload["monoFontId"] = this.monoFontId;
    payload["customCodeFontSize"] = this.customCodeFontSize;
    payload["codeWordBreak"] = this.codeWordBreak;
    payload["diffColorScheme"] = this.diffColorScheme;
    payload["diffLayout"] = this.diffLayout;
    payload["diffIgnoreWhitespace"] = this.diffIgnoreWhitespace;
    payload["customTerminalFontSize"] = this.customTerminalFontSize;
    payload["usageLimitsShowUsed"] = this.usageLimitsShowUsed;
    payload["mathRenderingEnabled"] = this.mathRenderingEnabled;

    payload["threadRowUniformHeight"] = this.threadRowUniformHeight;
    payload["threadRowCompact"] = this.threadRowCompact;
    payload["showRowMonogram"] = this.showRowMonogram;
    payload["showRowBranch"] = this.showRowBranch;
    payload["showRowModel"] = this.showRowModel;
    payload["showRowPr"] = this.showRowPr;
    payload["showRowTime"] = this.showRowTime;

    payload["navigationTabOrder"] = this.navigationTabOrder;
    payload["hiddenNavigationTabs"] = this.hiddenNavigationTabs;

    payload["followUpBehavior"] = this.followUpBehavior;
    payload["resizeImageAttachments"] = this.resizeImageAttachments;
    payload["streamingHapticsEnabled"] = this.streamingHapticsEnabled;
    payload["effortDisplay"] = this.effortDisplay;
    payload["showSkillsInSlashMenu"] = this.showSkillsInSlashMenu;
    payload["chatWidth"] = this.chatWidth;

    payload["composerEnterBehavior"] = this.composerEnterBehavior;

    payload["deviceNotificationsEnabled"] = this.deviceNotificationsEnabled;
    payload["notificationsOnlyWhenNeeded"] = this.notificationsOnlyWhenNeeded;
    payload["liveActivitiesEnabled"] = this.liveActivitiesEnabled;
    payload["notificationMode"] = this.notificationMode;
    payload["inAppNotificationsEnabled"] = this.inAppNotificationsEnabled;

    payload["speechLanguage"] = this.speechLanguage;
    payload["speechTranslateToEnglish"] = this.speechTranslateToEnglish;
    payload["speechSilenceFiltering"] = this.speechSilenceFiltering;
    payload["speechStreaming"] = this.speechStreaming;
    payload["speechRemoveFillerWords"] = this.speechRemoveFillerWords;
    payload["readAloudMode"] = this.readAloudMode;
    payload["speechCustomWords"] = this.speechCustomWords;

    payload["favoriteModels"] = this.favoriteModels;
    payload["hiddenModels"] = this.hiddenModels;

    payload["labsWarningAccepted"] = this.labsWarningAccepted;
    payload["boringSidebarEnabled"] = this.boringSidebarEnabled;

    this.runtime.saveClientPreferencesJson(JSON.stringify(payload)).catch(() => undefined);
  }

  private hydrateFromJson(raw: string): void {
    try {
      const parsed = JSON.parse(raw) as Record<string, Object>;
      if (parsed === null || typeof parsed !== "object") {
        return;
      }
      const s = (k: string, fb: string): string => (typeof parsed[k] === "string" ? (parsed[k] as string) : fb);
      const b = (k: string, fb: boolean): boolean => (typeof parsed[k] === "boolean" ? (parsed[k] as boolean) : fb);
      const n = (k: string, fb: number): number =>
        typeof parsed[k] === "number" && Number.isFinite(parsed[k] as number) ? (parsed[k] as number) : fb;

      this.language = s("language", this.language);
      const pg = s("projectGroupingMode", this.projectGroupingMode);
      if (pg === "repository" || pg === "repository_path" || pg === "separate") {
        this.projectGroupingMode = pg;
      }
      this.workingShelfEnabled = b("workingShelfEnabled", this.workingShelfEnabled);
      this.useLastProjectForNewThreads = b("useLastProjectForNewThreads", this.useLastProjectForNewThreads);
      this.lastProjectId = s("lastProjectId", this.lastProjectId);
      this.confirmThreadDelete = b("confirmThreadDelete", this.confirmThreadDelete);
      this.confirmThreadArchive = b("confirmThreadArchive", this.confirmThreadArchive);
      this.confirmTerminalClose = b("confirmTerminalClose", this.confirmTerminalClose);
      const tf = s("timestampFormat", this.timestampFormat);
      if (tf === "locale" || tf === "12-hour" || tf === "24-hour") {
        this.timestampFormat = tf;
      }

      const tp = s("themePreference", this.themePreference);
      if (tp === "system" || tp === "light" || tp === "dark") {
        this.themePreference = tp;
      }
      this.lightThemeId = s("lightThemeId", this.lightThemeId);
      this.darkThemeId = s("darkThemeId", this.darkThemeId);
      const tv = s("toolCallVisibility", this.toolCallVisibility);
      if (tv === "showAll" || tv === "hideSuccessful" || tv === "hideAll" || tv === "zen") {
        this.toolCallVisibility = tv;
      }
      this.baseFontSize = Math.max(12, Math.min(20, Math.round(n("baseFontSize", this.baseFontSize))));
      const uf = s("uiFontId", this.uiFontId);
      if (uf === "system" || uf === "dm-sans") this.uiFontId = uf;
      const mf = s("monoFontId", this.monoFontId);
      if (mf === "system" || mf === "meslo") this.monoFontId = mf;
      this.customCodeFontSize = Math.max(0, Math.min(18, Math.round(n("customCodeFontSize", this.customCodeFontSize))));
      this.codeWordBreak = b("codeWordBreak", this.codeWordBreak);
      const dcs = s("diffColorScheme", this.diffColorScheme);
      if (dcs === "red-green" || dcs === "blue-orange") this.diffColorScheme = dcs;
      const dl = s("diffLayout", this.diffLayout);
      if (dl === "stacked" || dl === "split") this.diffLayout = dl;
      this.diffIgnoreWhitespace = b("diffIgnoreWhitespace", this.diffIgnoreWhitespace);
      this.customTerminalFontSize = Math.max(
        0,
        Math.min(20, Math.round(n("customTerminalFontSize", this.customTerminalFontSize))),
      );
      this.usageLimitsShowUsed = b("usageLimitsShowUsed", this.usageLimitsShowUsed);
      this.mathRenderingEnabled = b("mathRenderingEnabled", this.mathRenderingEnabled);

      this.threadRowUniformHeight = b("threadRowUniformHeight", this.threadRowUniformHeight);
      this.threadRowCompact = b("threadRowCompact", this.threadRowCompact);
      this.showRowMonogram = b("showRowMonogram", this.showRowMonogram);
      this.showRowBranch = b("showRowBranch", this.showRowBranch);
      this.showRowModel = b("showRowModel", this.showRowModel);
      this.showRowPr = b("showRowPr", this.showRowPr);
      this.showRowTime = b("showRowTime", this.showRowTime);

      if (Array.isArray(parsed["navigationTabOrder"])) {
        const order: NavTabId[] = [];
        const rawArr = parsed["navigationTabOrder"] as Object[];
        for (let i = 0; i < rawArr.length; i++) {
          const item = rawArr[i];
          if (item === "chats" || item === "prs" || item === "issues" || item === "usage") {
            const tab: NavTabId = item as NavTabId;
            if (!order.includes(tab)) order.push(tab);
          }
        }
        for (let i = 0; i < DEFAULT_NAV_TAB_ORDER.length; i++) {
          if (!order.includes(DEFAULT_NAV_TAB_ORDER[i])) order.push(DEFAULT_NAV_TAB_ORDER[i]);
        }
        this.navigationTabOrder = order;
      }
      if (Array.isArray(parsed["hiddenNavigationTabs"])) {
        const hidden: NavTabId[] = [];
        const rawHidden = parsed["hiddenNavigationTabs"] as Object[];
        for (let i = 0; i < rawHidden.length; i++) {
          const item = rawHidden[i];
          if (item === "chats" || item === "prs" || item === "issues" || item === "usage") {
            const tab: NavTabId = item as NavTabId;
            if (!hidden.includes(tab)) hidden.push(tab);
          }
        }
        this.hiddenNavigationTabs = hidden;
      }

      const fu = s("followUpBehavior", this.followUpBehavior);
      if (fu === "steer" || fu === "queue") this.followUpBehavior = fu;
      this.resizeImageAttachments = b("resizeImageAttachments", this.resizeImageAttachments);
      this.streamingHapticsEnabled = b("streamingHapticsEnabled", this.streamingHapticsEnabled);
      const ed = s("effortDisplay", this.effortDisplay);
      if (ed === "label" || ed === "bars") this.effortDisplay = ed;
      this.showSkillsInSlashMenu = b("showSkillsInSlashMenu", this.showSkillsInSlashMenu);
      const cw = s("chatWidth", this.chatWidth);
      if (cw === "comfortable" || cw === "wide" || cw === "full") this.chatWidth = cw;

      const eb = s("composerEnterBehavior", this.composerEnterBehavior);
      if (eb === "send" || eb === "newline") this.composerEnterBehavior = eb;

      this.deviceNotificationsEnabled = b("deviceNotificationsEnabled", this.deviceNotificationsEnabled);
      this.notificationsOnlyWhenNeeded = b("notificationsOnlyWhenNeeded", this.notificationsOnlyWhenNeeded);
      this.liveActivitiesEnabled = b("liveActivitiesEnabled", this.liveActivitiesEnabled);
      const nm = s("notificationMode", this.notificationMode);
      if (nm === "off" || nm === "notifications" || nm === "sound" || nm === "notifications-and-sound") {
        this.notificationMode = nm;
      }
      this.inAppNotificationsEnabled = b("inAppNotificationsEnabled", this.inAppNotificationsEnabled);

      this.speechLanguage = s("speechLanguage", this.speechLanguage);
      this.speechTranslateToEnglish = b("speechTranslateToEnglish", this.speechTranslateToEnglish);
      this.speechSilenceFiltering = b("speechSilenceFiltering", this.speechSilenceFiltering);
      this.speechStreaming = b("speechStreaming", this.speechStreaming);
      this.speechRemoveFillerWords = b("speechRemoveFillerWords", this.speechRemoveFillerWords);
      const ra = s("readAloudMode", this.readAloudMode);
      if (ra === "off" || ra === "manual" || ra === "auto") this.readAloudMode = ra;
      this.speechCustomWords = s("speechCustomWords", this.speechCustomWords);

      if (Array.isArray(parsed["favoriteModels"])) {
        const favs: string[] = [];
        const rawFavs = parsed["favoriteModels"] as Object[];
        for (let i = 0; i < rawFavs.length; i++) {
          const item = rawFavs[i];
          if (typeof item === "string" && item.length > 0 && !favs.includes(item)) {
            favs.push(item);
          }
        }
        this.favoriteModels = favs;
      }
      if (Array.isArray(parsed["hiddenModels"])) {
        const hidden: string[] = [];
        const rawHiddenModels = parsed["hiddenModels"] as Object[];
        for (let i = 0; i < rawHiddenModels.length; i++) {
          const item = rawHiddenModels[i];
          if (typeof item === "string" && item.length > 0 && !hidden.includes(item)) {
            hidden.push(item);
          }
        }
        this.hiddenModels = hidden;
      }

      this.labsWarningAccepted = b("labsWarningAccepted", this.labsWarningAccepted);
      this.boringSidebarEnabled = b("boringSidebarEnabled", this.boringSidebarEnabled);
    } catch {
      // Ignore corrupt saved preferences and keep defaults.
    }
  }

  // ---- Model Picker helpers ----

  isModelFavorite(key: string): boolean {
    return this.favoriteModels.includes(key);
  }

  toggleModelFavorite(key: string): void {
    const next: string[] = [];
    let existed = false;
    for (let i = 0; i < this.favoriteModels.length; i++) {
      if (this.favoriteModels[i] === key) {
        existed = true;
      } else {
        next.push(this.favoriteModels[i]);
      }
    }
    if (!existed && key.length > 0) {
      next.push(key);
    }
    this.favoriteModels = next;
    this.persist();
  }

  isModelHidden(key: string): boolean {
    return this.hiddenModels.includes(key);
  }

  toggleModelHidden(key: string): void {
    const next: string[] = [];
    let existed = false;
    for (let i = 0; i < this.hiddenModels.length; i++) {
      if (this.hiddenModels[i] === key) {
        existed = true;
      } else {
        next.push(this.hiddenModels[i]);
      }
    }
    if (!existed && key.length > 0) {
      next.push(key);
    }
    this.hiddenModels = next;
    this.persist();
  }

  unhideAllModels(): void {
    if (this.hiddenModels.length === 0) {
      return;
    }
    this.hiddenModels = [];
    this.persist();
  }

  // ---- Navigation Tab helpers ----

  visibleNavigationTabs(): NavTabId[] {
    const out: NavTabId[] = [];
    for (let i = 0; i < this.navigationTabOrder.length; i++) {
      const tab = this.navigationTabOrder[i];
      if (!this.hiddenNavigationTabs.includes(tab)) {
        out.push(tab);
      }
    }
    return out;
  }

  isTabHidden(tab: NavTabId): boolean {
    return this.hiddenNavigationTabs.includes(tab);
  }

  toggleTabHidden(tab: NavTabId): void {
    const next: NavTabId[] = [];
    let existed = false;
    for (let i = 0; i < this.hiddenNavigationTabs.length; i++) {
      if (this.hiddenNavigationTabs[i] === tab) {
        existed = true;
      } else {
        next.push(this.hiddenNavigationTabs[i]);
      }
    }
    if (!existed) {
      // Never allow hiding all tabs (always keep at least 1 visible besides Settings).
      if (this.visibleNavigationTabs().length <= 1) {
        return;
      }
      next.push(tab);
    }
    this.hiddenNavigationTabs = next;
    this.persist();
  }

  moveTab(tab: NavTabId, delta: number): void {
    const idx = this.navigationTabOrder.indexOf(tab);
    const nextIdx = idx + delta;
    if (idx < 0 || nextIdx < 0 || nextIdx >= this.navigationTabOrder.length) {
      return;
    }
    const copy: NavTabId[] = [];
    for (let i = 0; i < this.navigationTabOrder.length; i++) {
      copy.push(this.navigationTabOrder[i]);
    }
    const tmp = copy[idx];
    copy[idx] = copy[nextIdx];
    copy[nextIdx] = tmp;
    this.navigationTabOrder = copy;
    this.persist();
  }

  resetNavigationTabs(): void {
    this.navigationTabOrder = ["chats", "prs", "issues", "usage"];
    this.hiddenNavigationTabs = [];
    this.persist();
  }

  resetThreadRows(): void {
    this.threadRowUniformHeight = false;
    this.threadRowCompact = false;
    this.showRowMonogram = true;
    this.showRowBranch = true;
    this.showRowModel = true;
    this.showRowPr = true;
    this.showRowTime = true;
    this.persist();
  }

  setThemePreference(pref: ColorSchemePreference): void {
    this.themePreference = pref;
    this.persist();
  }

  setBothThemeIds(id: string): void {
    this.lightThemeId = id;
    this.darkThemeId = id;
    this.persist();
  }

  setLightThemeId(id: string): void {
    this.lightThemeId = id;
    this.persist();
  }

  setDarkThemeId(id: string): void {
    this.darkThemeId = id;
    this.persist();
  }

  setBaseFontSize(pt: number): void {
    this.baseFontSize = Math.max(12, Math.min(20, Math.round(pt)));
    this.persist();
  }

  setCustomCodeFontSize(pt: number): void {
    this.customCodeFontSize = pt <= 0 ? 0 : Math.max(10, Math.min(18, Math.round(pt)));
    this.persist();
  }

  setCustomTerminalFontSize(pt: number): void {
    this.customTerminalFontSize = pt <= 0 ? 0 : Math.max(8, Math.min(20, Math.round(pt)));
    this.persist();
  }
}

export const preferencesStore: PreferencesStore = new PreferencesStore();
