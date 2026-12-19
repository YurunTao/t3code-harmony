/**
 * Official T3 Code HarmonyOS App Root:
 *  - Brand-new state (no environments & signed out): pure-black `WelcomeScreen` hero
 *  - Compact phone: sleek bottom tab bar (`Chats` / `PRs` / `Issues` / `Usage` / `Settings`),
 *    immersive Thread screen with floating Composer, ModelPicker sheet, and slide-in Workspace Tools
 *  - Medium (foldable) & Expanded (tablet/2in1): side-by-side `WorkspaceShell` + top mode tabs
 *  - Full T3 Connect (Google / GitHub / Email OAuth + Cloud Machines + Host Requests) + Local Pairing
 */

import { T3Icon, WorkspaceShell, breakpointStore, type T3IconName } from "uikit";
import {
  activeLanguage,
  AppStateManager,
  CloudStore,
  composerDraftStore,
  EnvironmentStore,
  hapticsManager,
  preferencesStore,
  ServerSettingsStore,
  ShellStore,
  ThreadStore,
  T3Runtime,
  T3RuntimeClient,
  themeStore,
  tr,
  voiceInputManager,
  type CreateThreadOptions,
  type DraftAttachmentItem,
  type ModelSelectionInput,
  type NavTabId,
  type PairingInput,
  type PendingRuntimeRequestView,
  type ProjectRow,
  type ProviderInfoView,
  type QueuedRunView,
  type ThreadRow,
} from "t3runtime";
import {
  ApprovalCard,
  Composer,
  ImageLightbox,
  ModelPickerSheet,
  NewChatSheet,
  PendingUserInputCard,
  QueuedMessagesBar,
  SessionList,
  ThreadTimeline,
} from "chats";
import {
  PairingScreen,
  SettingsHub,
  T3ConnectScreen,
  WelcomeScreen,
} from "settings";
import { ForgeStore, IssueList, PullRequestList, UsageDashboard, WorkflowView } from "forge";
import {
  DiffReviewView,
  FileBrowser,
  GitPanel,
  PreviewView,
  TerminalView,
  WorkspaceStore,
  type PreviewTarget,
} from "workspace";

type MainTab = "chats" | "prs" | "issues" | "usage" | "settings";
type InspectorTab = "git" | "diff" | "files" | "terminal" | "preview";
type UsageSubTab = "limits" | "analytics" | "workflows";
type OverlayPage = "none" | "newChat" | "pair" | "connect" | "modelPicker";

@Entry
@ComponentV2
struct Index {
  private cloudStore: CloudStore = new CloudStore();
  private envStore: EnvironmentStore = new EnvironmentStore();
  private shellStore: ShellStore = new ShellStore();
  private threadStore: ThreadStore = new ThreadStore();
  private workspaceStore: WorkspaceStore = new WorkspaceStore();
  private forgeStore: ForgeStore = new ForgeStore();
  private serverSettingsStore: ServerSettingsStore = new ServerSettingsStore();

  @Local mainTab: MainTab = "chats";
  @Local usageSubTab: UsageSubTab = "limits";
  @Local selectedThreadId: string = "";
  @Local activeOverlay: OverlayPage = "none";
  @Local newChatProjectId: string = "";
  @Local inspectorTab: InspectorTab = "git";
  @Local showInspectorOverlay: boolean = false;
  @Local sidebarOpen: boolean = true;
  @Local inspectorOpen: boolean = true;
  @Local settingsSidebarOpen: boolean = true;
  @Local showThreadMenu: boolean = false;
  @Local dismissedWelcome: boolean = false;
  @Local isBusy: boolean = false;
  @Local statusMessage: string = "";
  @Local lightboxUrl: string = "";
  @Local lightboxCaption: string = "";
  @Local settingsDetailOpen: boolean = false;
  @Local settingsMounted: boolean = false;
  @Local editingQueuedRun: QueuedRunView | null = null;
  @Local composerDockHeight: number = 84;

  private disposeAppState: (() => void) | null = null;
  private disposeThemeChange: (() => void) | null = null;
  private wasExpanded: boolean = false;

  onBackPress(): boolean {
    if (this.lightboxUrl.length > 0) {
      this.lightboxUrl = "";
      this.lightboxCaption = "";
      return true;
    }
    if (this.activeOverlay !== "none") {
      this.activeOverlay = "none";
      return true;
    }
    if (this.showInspectorOverlay) {
      if (this.inspectorTab === "files" && this.workspaceStore.selectedFileContent !== null) {
        this.workspaceStore.closeFile();
        return true;
      }
      this.showInspectorOverlay = false;
      this.workspaceStore.detachTerminal();
      return true;
    }
    if (this.showThreadMenu) {
      this.showThreadMenu = false;
      return true;
    }
    if (breakpointStore.isCompact && this.mainTab === "chats" && this.selectedThreadId.length > 0) {
      this.editingQueuedRun = null;
      this.selectedThreadId = "";
      this.threadStore.unbind();
      return true;
    }
    if (breakpointStore.isCompact && this.mainTab === "settings" && this.settingsDetailOpen) {
      this.settingsDetailOpen = false;
      this.serverSettingsStore.stopScheduledTasksWatch();
      return true;
    }
    if (this.mainTab !== "chats") {
      this.switchMainTab("chats");
      return true;
    }
    return false;
  }

  @Monitor("dismissedWelcome", "activeOverlay", "lightboxUrl")
  onChromeStateChange(): void {
    this.syncWindowChrome();
  }

  private syncWindowChrome(): void {
    const welcome = this.shouldShowWelcome();
    const isDark = welcome || this.lightboxUrl.length > 0 || themeStore.appearance === "dark";
    const bgColor = welcome || this.lightboxUrl.length > 0 ? "#000000" : themeStore.p.screen;
    breakpointStore.syncSystemBar(isDark, bgColor);
  }

  aboutToAppear(): void {
    const rt = this.runtime();
    this.cloudStore.bind(rt);
    this.syncWindowChrome();
    this.disposeThemeChange = themeStore.onThemeChange(() => {
      this.syncWindowChrome();
    });
    this.disposeAppState = AppStateManager.subscribe((state: "active" | "background") => {
      if (state === "background") {
        composerDraftStore.flushNow();
        void voiceInputManager.cancel();
        this.forgeStore.deactivate();
        this.serverSettingsStore.stopScheduledTasksWatch();
        this.workspaceStore.detachTerminal();
      } else {
        this.syncWindowChrome();
        if (this.mainTab === "prs" || this.mainTab === "issues" || this.mainTab === "usage") {
          this.forgeStore.activate(this.mainTab, this.usageSubTab);
        }
        if (this.isInspectorVisible() && this.inspectorTab === "terminal") {
          this.workspaceStore.connectTerminal();
        }
      }
    });
    this.envStore.bind(rt, (environmentId: string) => {
      if (environmentId.length > 0) {
        this.bindEnvironmentStores(environmentId);
      } else {
        this.shellStore.unbind();
        this.threadStore.unbind();
        this.workspaceStore.unbind();
        this.forgeStore.unbind();
        this.serverSettingsStore.bind(rt, "");
        this.selectedThreadId = "";
      }
      this.syncWindowChrome();
    });
  }

  aboutToDisappear(): void {
    if (this.disposeThemeChange !== null) {
      this.disposeThemeChange();
      this.disposeThemeChange = null;
    }
    if (this.disposeAppState !== null) {
      this.disposeAppState();
      this.disposeAppState = null;
    }
    this.threadStore.unbind();
    this.shellStore.unbind();
    this.workspaceStore.unbind();
    this.forgeStore.unbind();
    this.serverSettingsStore.unbind();
    this.envStore.unbind();
    this.cloudStore.unbind();
  }

  private runtime(): T3Runtime {
    return T3RuntimeClient.shared().getRuntime();
  }

  private isInspectorVisible(): boolean {
    return (
      this.mainTab === "chats" &&
      ((breakpointStore.isExpanded && this.inspectorOpen) ||
        (!breakpointStore.isExpanded && this.showInspectorOverlay))
    );
  }

  private switchMainTab(tab: MainTab): void {
    const sameTab = this.mainTab === tab;
    if (!sameTab) {
      this.mainTab = tab;
    } else if (tab === "settings" && this.settingsDetailOpen) {
      this.settingsDetailOpen = false;
      this.serverSettingsStore.stopScheduledTasksWatch();
    }
    if (tab === "settings") {
      this.settingsMounted = true;
    }
    if (tab === "prs" || tab === "issues" || tab === "usage") {
      this.forgeStore.activate(tab, this.usageSubTab);
    } else {
      this.forgeStore.deactivate();
    }
    if (tab !== "settings") {
      this.serverSettingsStore.stopScheduledTasksWatch();
    }
    if (tab === "chats" && this.isInspectorVisible()) {
      this.ensureWorkspaceBound(this.inspectorTab);
    }
  }

  private bindEnvironmentStores(environmentId: string): void {
    if (environmentId.length === 0) {
      return;
    }
    const rt = this.runtime();
    this.shellStore.bind(rt, environmentId);
    // Passive registration: zero eager RPCs or hidden WS streams on startup.
    this.forgeStore.setTarget(rt, environmentId);
    if (this.mainTab === "prs" || this.mainTab === "issues" || this.mainTab === "usage") {
      this.forgeStore.activate(this.mainTab, this.usageSubTab);
    }
    this.serverSettingsStore.bind(rt, environmentId);
    const cwd = this.shellStore.workspaceRootFor("");
    this.workspaceStore.bind(
      rt,
      environmentId,
      this.selectedThreadId,
      cwd,
      this.isInspectorVisible() ? this.inspectorTab : undefined,
    );
  }

  private selectEnvironment(environmentId: string): void {
    this.envStore.select(environmentId);
    this.threadStore.unbind();
    this.editingQueuedRun = null;
    this.selectedThreadId = "";
    this.showInspectorOverlay = false;
    this.showThreadMenu = false;
    this.bindEnvironmentStores(environmentId);
  }

  private selectThread(row: ThreadRow): void {
    const envId = this.envStore.selectedId;
    this.editingQueuedRun = null;
    this.selectedThreadId = row.id;
    this.switchMainTab("chats");
    this.showInspectorOverlay = false;
    this.showThreadMenu = false;
    this.threadStore.bind(this.runtime(), envId, row.id);
    const cwd = row.worktreePath.length > 0 ? row.worktreePath : this.shellStore.workspaceRootFor(row.projectId);
    this.workspaceStore.bind(
      this.runtime(),
      envId,
      row.id,
      cwd,
      this.isInspectorVisible() ? this.inspectorTab : undefined,
    );
  }

  private openNewChat(projectId?: string): void {
    this.shellStore.refreshOverview();
    if (projectId !== undefined && projectId.length > 0) {
      this.newChatProjectId = projectId;
    } else if (preferencesStore.useLastProjectForNewThreads && preferencesStore.lastProjectId.length > 0) {
      this.newChatProjectId = preferencesStore.lastProjectId;
    } else {
      this.newChatProjectId = "";
    }
    this.activeOverlay = "newChat";
  }

  private pair(input: PairingInput): void {
    this.isBusy = true;
    this.statusMessage = tr("Pairing…", "正在配对…");
    T3RuntimeClient.shared()
      .registerPairing(input)
      .then((environmentId: string) => {
        this.statusMessage = "";
        this.activeOverlay = "none";
        this.dismissedWelcome = true;
        this.mainTab = "chats";
        this.selectEnvironment(environmentId);
      })
      .catch((error: Error) => {
        const msg = error instanceof Error ? error.message : String(error);
        this.statusMessage = tr(`Pairing failed: ${msg}`, `配对失败：${msg}`);
      })
      .finally(() => {
        this.isBusy = false;
      });
  }

  private createThread(options: CreateThreadOptions): void {
    const envId = this.envStore.selectedId;
    if (envId.length === 0) {
      this.statusMessage = tr("Connect an environment first", "请先连接开发主机");
      return;
    }
    this.activeOverlay = "none";
    this.mainTab = "chats";
    if (options.projectId.length > 0) {
      preferencesStore.lastProjectId = options.projectId;
      preferencesStore.persist();
    }
    this.runtime()
      .createThread(envId, options)
      .then((threadId: string) => {
        this.selectedThreadId = threadId;
        this.threadStore.bind(this.runtime(), envId, threadId);
        const cwd = this.shellStore.workspaceRootFor(options.projectId);
        this.workspaceStore.bind(
          this.runtime(),
          envId,
          threadId,
          cwd,
          this.isInspectorVisible() ? this.inspectorTab : undefined,
        );
      })
      .catch((error: Error) => {
        const msg = error instanceof Error ? error.message : String(error);
        this.statusMessage = tr(`New chat failed: ${msg}`, `新建对话失败：${msg}`);
      });
  }

  private projects(): ProjectRow[] {
    return this.shellStore.projects;
  }

  private providers(): ProviderInfoView[] {
    return this.shellStore.overview !== null ? this.shellStore.overview.providers : [];
  }

  private activeThreadRow(): ThreadRow | null {
    for (let i = 0; i < this.shellStore.threads.length; i++) {
      if (this.shellStore.threads[i].id === this.selectedThreadId) {
        return this.shellStore.threads[i];
      }
    }
    return null;
  }

  private currentThreadTitle(): string {
    if (this.threadStore.view !== null && this.threadStore.view.title.length > 0) {
      return this.threadStore.view.title;
    }
    const row = this.activeThreadRow();
    return row !== null ? row.title : "T3 Code";
  }

  private currentThreadSubtitle(): string {
    const view = this.threadStore.view;
    const projectTitle =
      view !== null && view.projectId.length > 0 ? this.shellStore.projectTitleFor(view.projectId) : "";
    const branch = view !== null ? view.branch : "";
    if (projectTitle.length > 0 && branch.length > 0) {
      return `${projectTitle} · ${branch}`;
    }
    if (projectTitle.length > 0) {
      return projectTitle;
    }
    if (branch.length > 0) {
      return branch;
    }
    return "";
  }

  private activeEditingQueuedRun(): QueuedRunView | null {
    const cur = this.editingQueuedRun;
    if (cur === null) {
      return null;
    }
    for (let i = 0; i < this.threadStore.queuedRuns.length; i++) {
      if (this.threadStore.queuedRuns[i].runId === cur.runId) {
        return cur;
      }
    }
    return null;
  }

  private activeCwd(): string {
    if (this.threadStore.view !== null) {
      if (this.threadStore.view.worktreePath.length > 0) {
        return this.threadStore.view.worktreePath;
      }
      if (this.threadStore.view.projectId.length > 0) {
        return this.shellStore.workspaceRootFor(this.threadStore.view.projectId);
      }
    }
    return this.shellStore.workspaceRootFor("");
  }

  private ensureWorkspaceBound(tab?: InspectorTab): void {
    const envId = this.envStore.selectedId;
    if (envId.length === 0) {
      return;
    }
    const targetTab: InspectorTab = tab ?? this.inspectorTab;
    this.workspaceStore.bind(this.runtime(), envId, this.selectedThreadId, this.activeCwd(), targetTab);
  }

  private shouldShowWelcome(): boolean {
    return (
      !this.dismissedWelcome &&
      this.activeOverlay === "none" &&
      this.envStore.environments.length === 0 &&
      this.cloudStore.account === null
    );
  }

  private inCompactThreadDetail(): boolean {
    return (
      breakpointStore.isCompact &&
      this.mainTab === "chats" &&
      (this.selectedThreadId.length > 0 || this.showInspectorOverlay)
    );
  }

  @Builder
  overlayHeader(title: string) {
    Row({ space: 8 }) {
      Text(title)
        .fontSize(18)
        .fontWeight(FontWeight.Bold)
        .fontColor(themeStore.p.headerForeground)
        .layoutWeight(1)
      Button(tr("Done", "完成"))
        .fontSize(14)
        .fontWeight(FontWeight.Medium)
        .height(34)
        .borderRadius(12)
        .backgroundColor(themeStore.p.cardAlt)
        .fontColor(themeStore.p.foreground)
        .onClick(() => {
          this.activeOverlay = "none";
        })
    }
    .width("100%")
    .padding({
      left: 16 + breakpointStore.leftInsetVp,
      right: 12 + breakpointStore.rightInsetVp,
      top: breakpointStore.topInsetVp + 10,
      bottom: 10,
    })
    .backgroundColor(themeStore.p.header)
  }

  @Builder
  mainHeader() {
    Row({ space: 8 }) {
      if (this.inCompactThreadDetail()) {
        Row() {
          T3Icon({ name: "arrow_left", iconSize: 18, color: themeStore.p.foreground })
        }
        .width(34)
        .height(34)
        .borderRadius(17)
        .justifyContent(FlexAlign.Center)
        .alignItems(VerticalAlign.Center)
        .backgroundColor(themeStore.p.cardAlt)
        .onClick(() => {
          hapticsManager.selection();
          if (this.showInspectorOverlay) {
            this.showInspectorOverlay = false;
          } else {
            this.selectedThreadId = "";
            this.showThreadMenu = false;
            this.threadStore.unbind();
          }
        })

        Column({ space: 1 }) {
          Text(this.showInspectorOverlay ? tr("Workspace Tools", "工作区工具") : this.currentThreadTitle())
            .fontSize(16)
            .fontWeight(FontWeight.Bold)
            .fontColor(themeStore.p.headerForeground)
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
          if (!this.showInspectorOverlay && this.currentThreadSubtitle().length > 0) {
            Text(this.currentThreadSubtitle())
              .fontSize(11)
              .fontColor(themeStore.p.muted)
              .maxLines(1)
              .textOverflow({ overflow: TextOverflow.Ellipsis })
          }
        }
        .alignItems(HorizontalAlign.Start)
        .layoutWeight(1)

        Row() {
          T3Icon({
            name: this.showInspectorOverlay ? "messages" : "sidebar_right",
            iconSize: 17,
            color: this.showInspectorOverlay ? themeStore.p.primaryForeground : themeStore.p.foreground,
          })
        }
        .width(34)
        .height(34)
        .borderRadius(17)
        .justifyContent(FlexAlign.Center)
        .alignItems(VerticalAlign.Center)
        .backgroundColor(this.showInspectorOverlay ? themeStore.p.primary : themeStore.p.cardAlt)
        .onClick(() => {
          hapticsManager.selection();
          this.showInspectorOverlay = !this.showInspectorOverlay;
          if (this.showInspectorOverlay) {
            this.ensureWorkspaceBound(this.inspectorTab);
          } else {
            this.workspaceStore.detachTerminal();
          }
        })

        if (!this.showInspectorOverlay) {
          Row() {
            T3Icon({ name: "dots", iconSize: 18, color: themeStore.p.foreground })
          }
          .width(34)
          .height(34)
          .borderRadius(17)
          .justifyContent(FlexAlign.Center)
          .alignItems(VerticalAlign.Center)
          .backgroundColor(themeStore.p.cardAlt)
          .onClick(() => {
            hapticsManager.tap();
            this.showThreadMenu = !this.showThreadMenu;
          })
        }
      } else {
        if (!breakpointStore.isCompact && (this.mainTab === "chats" || this.mainTab === "settings")) {
          Row() {
            T3Icon({
              name: "sidebar_left",
              iconSize: 18,
              color:
                (this.mainTab === "chats" ? this.sidebarOpen : this.settingsSidebarOpen)
                  ? themeStore.p.foreground
                  : themeStore.p.primaryForeground,
            })
          }
          .width(34)
          .height(34)
          .borderRadius(17)
          .justifyContent(FlexAlign.Center)
          .alignItems(VerticalAlign.Center)
          .backgroundColor(
            (this.mainTab === "chats" ? this.sidebarOpen : this.settingsSidebarOpen)
              ? themeStore.p.cardAlt
              : themeStore.p.primary,
          )
          .onClick(() => {
            hapticsManager.selection();
            if (this.mainTab === "chats") {
              this.sidebarOpen = !this.sidebarOpen;
            } else {
              this.settingsSidebarOpen = !this.settingsSidebarOpen;
            }
          })
        }

        Text(
          this.mainTab === "chats"
            ? "T3 Code"
            : this.mainTab === "prs"
              ? tr("Pull Requests", "拉取请求")
              : this.mainTab === "issues"
                ? tr("Issues", "议题")
                : this.mainTab === "usage"
                  ? tr("Usage & Runs", "用量与任务")
                  : tr("Settings", "设置"),
        )
          .fontSize(20)
          .fontWeight(FontWeight.Bold)
          .fontColor(themeStore.p.headerForeground)
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
          .layoutWeight(1)

        if (!breakpointStore.isCompact) {
          // Desktop / tablet top mode switcher (respects Navigation Tabs order & visibility)
          Row({ space: 6 }) {
            ForEach(
              preferencesStore.visibleNavigationTabs(),
              (tab: NavTabId) => {
                this.desktopNavChip(tab)
              },
              (tab: NavTabId) =>
                `${tab}-${this.mainTab === tab ? 1 : 0}-${activeLanguage()}-${preferencesStore.hiddenNavigationTabs.length}`,
            )
            this.desktopNavChip("settings")
          }
        }

        if (this.mainTab === "chats") {
          Row({ space: 5 }) {
            T3Icon({
              name: "cloud",
              iconSize: 15,
              color: this.cloudStore.account !== null ? themeStore.p.online : themeStore.p.foreground,
            })
            Text(this.cloudStore.account !== null ? tr("Cloud", "云端") : tr("Connect", "连接"))
              .fontSize(12)
              .fontWeight(FontWeight.Medium)
              .fontColor(this.cloudStore.account !== null ? themeStore.p.online : themeStore.p.foreground)
          }
          .height(32)
          .padding({ left: 10, right: 11 })
          .borderRadius(16)
          .alignItems(VerticalAlign.Center)
          .backgroundColor(
            this.cloudStore.account !== null ? `${themeStore.p.online}22` : themeStore.p.cardAlt,
          )
          .onClick(() => {
            hapticsManager.tap();
            this.activeOverlay = "connect";
          })
        } else if (this.mainTab === "prs" || this.mainTab === "issues" || this.mainTab === "usage") {
          Row() {
            T3Icon({ name: "refresh", iconSize: 16, color: themeStore.p.foreground })
          }
          .width(34)
          .height(34)
          .borderRadius(17)
          .justifyContent(FlexAlign.Center)
          .alignItems(VerticalAlign.Center)
          .backgroundColor(themeStore.p.cardAlt)
          .onClick(() => {
            hapticsManager.tap();
            this.forgeStore.refresh();
          })
        }

        if (!breakpointStore.isCompact && this.mainTab === "chats") {
          if (breakpointStore.isExpanded) {
            Row() {
              T3Icon({
                name: "sidebar_right",
                iconSize: 18,
                color: this.inspectorOpen ? themeStore.p.foreground : themeStore.p.primaryForeground,
              })
            }
            .width(34)
            .height(34)
            .borderRadius(17)
            .justifyContent(FlexAlign.Center)
            .alignItems(VerticalAlign.Center)
            .backgroundColor(this.inspectorOpen ? themeStore.p.cardAlt : themeStore.p.primary)
            .onClick(() => {
              hapticsManager.selection();
              this.inspectorOpen = !this.inspectorOpen;
              if (this.inspectorOpen) {
                this.ensureWorkspaceBound(this.inspectorTab);
              } else {
                this.workspaceStore.detachTerminal();
              }
            })
          } else if (this.selectedThreadId.length > 0) {
            Row() {
              T3Icon({
                name: "sidebar_right",
                iconSize: 18,
                color: this.showInspectorOverlay ? themeStore.p.primaryForeground : themeStore.p.foreground,
              })
            }
            .width(34)
            .height(34)
            .borderRadius(17)
            .justifyContent(FlexAlign.Center)
            .alignItems(VerticalAlign.Center)
            .backgroundColor(this.showInspectorOverlay ? themeStore.p.primary : themeStore.p.cardAlt)
            .onClick(() => {
              hapticsManager.selection();
              this.showInspectorOverlay = !this.showInspectorOverlay;
              if (this.showInspectorOverlay) {
                this.ensureWorkspaceBound(this.inspectorTab);
              } else {
                this.workspaceStore.detachTerminal();
              }
            })
          }
        }
      }
    }
    .width("100%")
    .padding({
      left: 14 + breakpointStore.leftInsetVp,
      right: 12 + breakpointStore.rightInsetVp,
      top: breakpointStore.topInsetVp + 10,
      bottom: 10,
    })
    .backgroundColor(themeStore.p.header)
  }

  private mainTabLabel(tab: MainTab): string {
    if (tab === "chats") return tr("Chats", "对话");
    if (tab === "prs") return tr("PRs", "PR");
    if (tab === "issues") return tr("Issues", "议题");
    if (tab === "usage") return tr("Usage", "用量");
    return tr("Settings", "设置");
  }

  private mainTabIconName(tab: MainTab): T3IconName {
    if (tab === "chats") return "messages";
    if (tab === "prs") return "git_pr";
    if (tab === "issues") return "circle_dot";
    if (tab === "usage") return "chart_bar";
    return "settings";
  }

  private inspectorTabLabel(tab: InspectorTab): string {
    if (tab === "git") return "Git";
    if (tab === "diff") return tr("Diff", "差异");
    if (tab === "files") return tr("Files", "文件");
    if (tab === "terminal") return tr("Term", "终端");
    return tr("Web", "预览");
  }

  @Builder
  desktopNavChip(tab: MainTab) {
    Row({ space: 5 }) {
      T3Icon({
        name: this.mainTabIconName(tab),
        iconSize: 14,
        color: this.mainTab === tab ? themeStore.p.primaryForeground : themeStore.p.muted,
      })
      Text(this.mainTabLabel(tab))
        .fontSize(12)
        .fontWeight(this.mainTab === tab ? FontWeight.Bold : FontWeight.Normal)
        .fontColor(this.mainTab === tab ? themeStore.p.primaryForeground : themeStore.p.foreground)
    }
    .height(30)
    .padding({ left: 10, right: 11 })
    .borderRadius(15)
    .alignItems(VerticalAlign.Center)
    .backgroundColor(this.mainTab === tab ? themeStore.p.primary : themeStore.p.cardAlt)
    .onClick(() => {
      hapticsManager.selection();
      this.switchMainTab(tab);
    })
  }

  @Builder
  bottomTabItem(tab: MainTab) {
    Column({ space: 3 }) {
      Row() {
        T3Icon({
          name: this.mainTabIconName(tab),
          iconSize: 20,
          color: this.mainTab === tab ? themeStore.p.primary : themeStore.p.muted,
        })
      }
      .padding({ left: 14, right: 14, top: 3, bottom: 3 })
      .borderRadius(14)
      .backgroundColor(this.mainTab === tab ? `${themeStore.p.primary}1F` : Color.Transparent)
      Text(this.mainTabLabel(tab))
        .fontSize(10)
        .fontWeight(this.mainTab === tab ? FontWeight.Bold : FontWeight.Medium)
        .fontColor(this.mainTab === tab ? themeStore.p.primary : themeStore.p.muted)
    }
    .layoutWeight(1)
    .height(56)
    .justifyContent(FlexAlign.Center)
    .alignItems(HorizontalAlign.Center)
    .onClick(() => {
      hapticsManager.selection();
      this.switchMainTab(tab);
    })
  }

  @Builder
  bottomTabBar() {
    Row() {
      ForEach(
        preferencesStore.visibleNavigationTabs(),
        (tab: NavTabId) => {
          this.bottomTabItem(tab)
        },
        (tab: NavTabId) =>
          `${tab}-${this.mainTab === tab ? 1 : 0}-${activeLanguage()}-${preferencesStore.hiddenNavigationTabs.length}`,
      )
      this.bottomTabItem("settings")
    }
    .width("100%")
    .padding({
      left: breakpointStore.leftInsetVp,
      right: breakpointStore.rightInsetVp,
      bottom: breakpointStore.bottomInsetVp,
    })
    .backgroundColor(themeStore.p.header)
    .border({ width: { top: 1 }, color: themeStore.p.borderSubtle })
  }

  @Builder
  sidebar() {
    SessionList({
      environments: this.envStore.environments,
      projects: this.shellStore.projects,
      threads: this.shellStore.threads,
      selectedEnvironmentId: this.envStore.selectedId,
      selectedThreadId: this.selectedThreadId,
      status: this.shellStore.status,
      onSelectEnvironment: (id: string) => {
        this.selectEnvironment(id);
      },
      onSelectThread: (row: ThreadRow) => {
        this.selectThread(row);
      },
      onNewChat: (projectId?: string) => {
        this.openNewChat(projectId);
      },
      onAddEnvironment: () => {
        this.activeOverlay = "connect";
      },
      onRefresh: () => {
        if (this.envStore.selectedId.length > 0) {
          this.shellStore.refreshOverview();
          this.runtime().retryEnvironment(this.envStore.selectedId).catch(() => undefined);
        }
      },
      onPinThread: (threadId: string, pinned: boolean) => {
        this.shellStore.pinThread(threadId, pinned);
      },
      onSettleThread: (threadId: string, settled: boolean) => {
        this.shellStore.settleThread(threadId, settled);
      },
      onArchiveThread: (threadId: string, archived: boolean) => {
        this.shellStore.archiveThread(threadId, archived);
      },
      onDeleteThread: (threadId: string) => {
        this.shellStore.deleteThread(threadId);
        if (this.selectedThreadId === threadId) {
          this.selectedThreadId = "";
          this.threadStore.unbind();
        }
      },
    })
  }

  @Builder
  threadDetailContent() {
    if (this.envStore.environments.length === 0) {
      Column({ space: 12 }) {
        Text(tr("No computer connected yet", "尚未连接开发主机"))
          .fontSize(17)
          .fontWeight(FontWeight.Bold)
          .fontColor(themeStore.p.foreground)
        Text(tr("Sign in to T3 Connect or pair a local server to start chatting.", "登录 T3 Connect 或配对局域网主机即可开始对话。"))
          .fontSize(13)
          .fontColor(themeStore.p.muted)
          .textAlign(TextAlign.Center)
        Row({ space: 10 }) {
          Button("T3 Connect")
            .fontSize(14)
            .fontWeight(FontWeight.Bold)
            .height(42)
            .padding({ left: 18, right: 18, top: 0, bottom: 0 })
            .borderRadius(14)
            .backgroundColor(themeStore.p.primary)
            .fontColor(themeStore.p.primaryForeground)
            .onClick(() => {
              this.activeOverlay = "connect";
            })
          Button(tr("Pair Locally", "局域网配对"))
            .fontSize(14)
            .fontWeight(FontWeight.Medium)
            .height(42)
            .padding({ left: 18, right: 18, top: 0, bottom: 0 })
            .borderRadius(14)
            .backgroundColor(themeStore.p.groupedCard)
            .fontColor(themeStore.p.foreground)
            .border({ width: 1, color: themeStore.p.border })
            .onClick(() => {
              this.activeOverlay = "pair";
            })
        }
      }
      .width("100%")
      .height("100%")
      .padding(24)
      .justifyContent(FlexAlign.Center)
      .alignItems(HorizontalAlign.Center)
    } else if (this.selectedThreadId.length === 0) {
      Column({ space: 12 }) {
        Text(tr("Select a thread or start a new chat", "请选择一个会话或发起新对话"))
          .fontSize(16)
          .fontWeight(FontWeight.Medium)
          .fontColor(themeStore.p.muted)
        Button(tr("New Chat", "新建对话"))
          .fontSize(14)
          .fontWeight(FontWeight.Medium)
          .height(40)
          .borderRadius(14)
          .backgroundColor(themeStore.p.primary)
          .fontColor(themeStore.p.primaryForeground)
          .onClick(() => {
            this.openNewChat();
          })
      }
      .width("100%")
      .height("100%")
      .justifyContent(FlexAlign.Center)
      .alignItems(HorizontalAlign.Center)
    } else {
      Column() {
        // Tablet / wide-screen thread pane header (phone uses mainHeader)
        if (!breakpointStore.isCompact) {
          Row({ space: 8 }) {
            Column({ space: 2 }) {
              Text(this.currentThreadTitle())
                .fontSize(16)
                .fontWeight(FontWeight.Bold)
                .fontColor(themeStore.p.foreground)
                .maxLines(1)
                .textOverflow({ overflow: TextOverflow.Ellipsis })
              if (this.currentThreadSubtitle().length > 0) {
                Text(this.currentThreadSubtitle())
                  .fontSize(12)
                  .fontColor(themeStore.p.muted)
                  .maxLines(1)
                  .textOverflow({ overflow: TextOverflow.Ellipsis })
              }
            }
            .alignItems(HorizontalAlign.Start)
            .layoutWeight(1)

            Row() {
              T3Icon({ name: "dots", iconSize: 18, color: themeStore.p.foreground })
            }
            .width(32)
            .height(32)
            .borderRadius(16)
            .justifyContent(FlexAlign.Center)
            .alignItems(VerticalAlign.Center)
            .backgroundColor(themeStore.p.cardAlt)
            .onClick(() => {
              hapticsManager.tap();
              this.showThreadMenu = !this.showThreadMenu;
            })
          }
          .width("100%")
          .padding({ left: 16, right: 12, top: 8, bottom: 8 })
          .backgroundColor(themeStore.p.screen)
          .border({ width: { bottom: 1 }, color: themeStore.p.borderSubtle })
        }

        // Optional thread action bar (Pin / Settle / Archive / Delete)
        if (this.showThreadMenu) {
          Row({ space: 6 }) {
            Button(this.activeThreadRow()?.pinned === true ? tr("Unpin", "取消置顶") : tr("Pin", "置顶"))
              .fontSize(12)
              .height(30)
              .borderRadius(10)
              .layoutWeight(1)
              .backgroundColor(themeStore.p.cardAlt)
              .fontColor(themeStore.p.foreground)
              .onClick(() => {
                const row = this.activeThreadRow();
                this.showThreadMenu = false;
                if (row !== null) {
                  this.shellStore.pinThread(row.id, !row.pinned);
                }
              })
            Button(this.activeThreadRow()?.settled === true ? tr("Reopen", "重新打开") : tr("Settle", "完结"))
              .fontSize(12)
              .height(30)
              .borderRadius(10)
              .layoutWeight(1)
              .backgroundColor(themeStore.p.cardAlt)
              .fontColor(themeStore.p.foreground)
              .onClick(() => {
                const row = this.activeThreadRow();
                this.showThreadMenu = false;
                if (row !== null) {
                  this.shellStore.settleThread(row.id, !row.settled);
                }
              })
            Button(tr("Archive", "归档"))
              .fontSize(12)
              .height(30)
              .borderRadius(10)
              .layoutWeight(1)
              .backgroundColor(themeStore.p.cardAlt)
              .fontColor(themeStore.p.foreground)
              .onClick(() => {
                const tid = this.selectedThreadId;
                this.showThreadMenu = false;
                this.shellStore.archiveThread(tid, true);
                this.selectedThreadId = "";
                this.threadStore.unbind();
              })
            Button(tr("Delete", "删除"))
              .fontSize(12)
              .height(30)
              .borderRadius(10)
              .layoutWeight(1)
              .backgroundColor(themeStore.p.dangerBackground)
              .fontColor(themeStore.p.danger)
              .onClick(() => {
                const tid = this.selectedThreadId;
                this.showThreadMenu = false;
                this.shellStore.deleteThread(tid);
                this.selectedThreadId = "";
                this.threadStore.unbind();
              })
          }
          .width("100%")
          .padding({ left: 12, right: 12, top: 8, bottom: 8 })
          .backgroundColor(themeStore.p.groupedCard)
          .border({ width: { bottom: 1 }, color: themeStore.p.borderSubtle })
        }

        if (this.threadStore.error !== null && this.threadStore.error.length > 0) {
          Text(this.threadStore.error)
            .fontSize(12)
            .fontColor(themeStore.p.danger)
            .width("100%")
            .padding({ left: 14, right: 14, top: 8, bottom: 8 })
            .backgroundColor(themeStore.p.dangerBackground)
        }

        Stack({ alignContent: Alignment.Bottom }) {
          ThreadTimeline({
            environmentId: this.envStore.selectedId,
            threadId: this.selectedThreadId,
            cwd: this.activeCwd(),
            items: this.threadStore.view === null ? [] : this.threadStore.view.items,
            pendingRequests: this.threadStore.pendingRequests,
            isRunning: this.threadStore.isRunning,
            activeToolLabel: this.threadStore.activeToolLabel,
            revision: this.threadStore.revision,
            toolCallVisibility: preferencesStore.toolCallVisibility,
            bottomContentOffset: this.composerDockHeight,
            onRespondApproval: (requestId: string, decision: string) => {
              this.threadStore.respondApproval(requestId, decision);
            },
            onSubmitUserInput: (requestId: string, answers: Object) => {
              this.threadStore.respondUserInput(requestId, answers);
            },
            onApprovePlan: (planId: string) => {
              this.threadStore.approvePlan(planId);
            },
            onOpenImage: (url: string, caption: string) => {
              this.lightboxUrl = url;
              this.lightboxCaption = caption;
            },
          })

          // Subtle bottom fade scrim so scrolling messages melt behind the floating Composer pill
          Column()
            .width("100%")
            .height(Math.min(130, Math.max(72, this.composerDockHeight + 16)))
            .hitTestBehavior(HitTestMode.None)
            .linearGradient({
              direction: GradientDirection.Bottom,
              colors: [[`${themeStore.p.screen.length === 7 ? "#00" + themeStore.p.screen.slice(1) : "#00000000"}`, 0.0], [themeStore.p.screen, 0.85]],
            })

          // Official floating bottom dock: Request Cards + Queued Pill + Capsule Composer
          Column({ space: 6 }) {
            if (this.threadStore.pendingRequests.length > 0) {
              Column({ space: 8 }) {
                ForEach(this.threadStore.pendingRequests, (req: PendingRuntimeRequestView) => {
                  if (req.kind === "user_input") {
                    PendingUserInputCard({
                      request: req,
                      busy: this.threadStore.respondingRequestId === req.requestId,
                      maxCardHeight: breakpointStore.isCompact ? 340 : 440,
                      onSubmit: (requestId: string, answers: Object) => {
                        this.threadStore.respondUserInput(requestId, answers);
                      },
                      onDismiss: (requestId: string) => {
                        this.threadStore.dismissUserInput(requestId);
                      },
                    })
                  } else {
                    ApprovalCard({
                      request: req,
                      busy: this.threadStore.respondingRequestId === req.requestId,
                      onRespond: (requestId: string, decision: string) => {
                        this.threadStore.respondApproval(requestId, decision);
                      },
                    })
                  }
                }, (req: PendingRuntimeRequestView) => `${req.requestId}-${req.questions.length}-${req.options.length}-${req.canRespond ? 1 : 0}`)
              }
              .width("100%")
              .padding({ left: 12, right: 12, top: 4, bottom: 2 })
            }

            QueuedMessagesBar({
              queuedRuns: this.threadStore.queuedRuns,
              queueHeld: this.threadStore.queueHeld,
              canSendNow: this.threadStore.canSendQueuedNow,
              canPromoteToSteer: this.threadStore.canPromoteQueuedToSteer,
              busyRunId: this.threadStore.queueBusyRunId,
              editingRunId: this.activeEditingQueuedRun() !== null ? this.activeEditingQueuedRun()!.runId : "",
              onSendNow: (runId: string) => {
                if (this.editingQueuedRun !== null && this.editingQueuedRun.runId === runId) {
                  this.editingQueuedRun = null;
                }
                this.threadStore.sendQueuedNow(runId);
              },
              onResumeQueue: () => {
                this.threadStore.resumeQueue();
              },
              onEdit: (item: QueuedRunView) => {
                this.editingQueuedRun = item;
              },
              onReorder: (runId: string, beforeRunId: string | null) => {
                this.threadStore.reorderQueuedRun(runId, beforeRunId);
              },
              onRemove: (runId: string) => {
                if (this.editingQueuedRun !== null && this.editingQueuedRun.runId === runId) {
                  this.editingQueuedRun = null;
                }
                this.threadStore.removeQueuedRun(runId);
              },
            })

            Composer({
              threadId: this.selectedThreadId,
              isRunning: this.threadStore.isRunning,
              uploading: this.threadStore.uploadingAttachments,
              modelLabel: this.threadStore.view !== null ? this.threadStore.view.modelDisplayName : "",
              effortLabel: this.threadStore.view !== null ? this.threadStore.view.effort : "",
              interactionMode: this.threadStore.view !== null ? this.threadStore.view.interactionMode : "default",
              runtimeMode: this.threadStore.view !== null ? this.threadStore.view.runtimeMode : "full-access",
              editingQueuedRun: this.activeEditingQueuedRun(),
              onSend: (text: string) => {
                this.threadStore.send(text);
              },
              onSendWithAttachments: (text: string, attachments: DraftAttachmentItem[]): Promise<string> => {
                return this.threadStore.sendWithAttachments(text, attachments);
              },
              onStop: () => {
                this.threadStore.stop();
              },
              onOpenModelPicker: () => {
                this.shellStore.refreshOverview();
                this.activeOverlay = "modelPicker";
              },
              onTogglePlanMode: () => {
                const current = this.threadStore.view !== null ? this.threadStore.view.interactionMode : "default";
                this.threadStore.setInteractionMode(current === "plan" ? "default" : "plan");
              },
              onSaveQueuedEdit: (runId: string, text: string) => {
                this.editingQueuedRun = null;
                this.threadStore.editQueuedRun(runId, text);
              },
              onCancelQueuedEdit: () => {
                this.editingQueuedRun = null;
              },
            })
          }
          .width("100%")
          .constraintSize({
            maxWidth:
              preferencesStore.chatWidth === "full"
                ? 2400
                : preferencesStore.chatWidth === "wide"
                  ? 980
                  : 760,
          })
          .onAreaChange((_oldArea: Area, newArea: Area) => {
            const h = Math.round(Number(newArea.height) / 4) * 4;
            if (h > 0 && Math.abs(h - this.composerDockHeight) >= 4) {
              this.composerDockHeight = h;
            }
          })
        }
        .layoutWeight(1)
        .width("100%")
      }
      .width("100%")
      .height("100%")
      .backgroundColor(themeStore.p.screen)
    }
  }

  @Builder
  inspectorTabButton(tab: InspectorTab) {
    Button(this.inspectorTabLabel(tab))
      .fontSize(12)
      .fontWeight(this.inspectorTab === tab ? FontWeight.Bold : FontWeight.Normal)
      .height(30)
      .borderRadius(10)
      .layoutWeight(1)
      .backgroundColor(this.inspectorTab === tab ? themeStore.p.primary : themeStore.p.cardAlt)
      .fontColor(this.inspectorTab === tab ? themeStore.p.primaryForeground : themeStore.p.foreground)
      .onClick(() => {
        this.inspectorTab = tab;
        this.ensureWorkspaceBound(tab);
        if (tab === "terminal") {
          this.workspaceStore.connectTerminal();
        }
      })
  }

  @Builder
  inspector() {
    Column() {
      Row({ space: 5 }) {
        this.inspectorTabButton("git")
        this.inspectorTabButton("diff")
        this.inspectorTabButton("files")
        this.inspectorTabButton("terminal")
        this.inspectorTabButton("preview")
      }
      .width("100%")
      .padding({ left: 8, right: 8, top: 8, bottom: 8 })
      .backgroundColor(themeStore.p.header)

      Divider().color(themeStore.p.borderSubtle)

      if (this.inspectorTab === "git") {
        Column() {
          GitPanel({
            gitStatus: this.workspaceStore.gitStatus,
            commits: this.workspaceStore.commits,
            loading: this.workspaceStore.loading,
            onSelectFile: (path: string) => {
              this.workspaceStore.openDiffByPath(path);
              this.inspectorTab = "diff";
            },
            onRefresh: () => {
              this.ensureWorkspaceBound("git");
              this.workspaceStore.refresh("git");
            },
            onPull: () => {
              this.workspaceStore.pull();
            },
          })
        }
        .layoutWeight(1)
        .width("100%")
      } else if (this.inspectorTab === "diff") {
        Column() {
          DiffReviewView({
            diff: this.workspaceStore.selectedDiff,
            availableDiffs: this.workspaceStore.threadDiffs,
            onSelectDiff: (path: string) => {
              this.workspaceStore.selectThreadDiff(path);
            },
            onCommentToAgent: (comment: string) => {
              this.threadStore.send(comment);
              this.showInspectorOverlay = false;
            },
          })
        }
        .layoutWeight(1)
        .width("100%")
      } else if (this.inspectorTab === "files") {
        Column() {
          FileBrowser({
            tree: this.workspaceStore.fileTree,
            currentDirectory: this.workspaceStore.currentDirectory,
            fileContent: this.workspaceStore.selectedFileContent,
            onOpenDirectory: (dir: string) => {
              this.workspaceStore.loadDirectory(dir);
            },
            onSelectFile: (path: string) => {
              this.workspaceStore.openFile(path);
            },
            onCloseFile: () => {
              this.workspaceStore.closeFile();
            },
          })
        }
        .layoutWeight(1)
        .width("100%")
      } else if (this.inspectorTab === "terminal") {
        Column() {
          TerminalView({
            output: this.workspaceStore.terminalOutput,
            connected: this.workspaceStore.terminalConnected,
            onConnect: () => {
              this.ensureWorkspaceBound("terminal");
              this.workspaceStore.connectTerminal();
            },
            onSendInput: (data: string) => {
              this.workspaceStore.sendTerminalInput(data);
            },
            onClear: () => {
              this.workspaceStore.clearTerminalBuffer();
            },
          })
        }
        .layoutWeight(1)
        .width("100%")
      } else {
        Column() {
          PreviewView({
            sessions: this.workspaceStore.previews,
            target: this.workspaceStore.preview,
            onSelectTarget: (target: PreviewTarget) => {
              this.workspaceStore.openPreview(target);
            },
          })
        }
        .layoutWeight(1)
        .width("100%")
      }
    }
    .width("100%")
    .height("100%")
    .padding({ bottom: breakpointStore.inputBottomInsetVp })
    .backgroundColor(themeStore.p.drawer)
  }

  @Builder
  settingsBody() {
    Column() {
      SettingsHub({
        cloudStore: this.cloudStore,
        serverStore: this.serverSettingsStore,
        environments: this.envStore.environments,
        selectedEnvironmentId: this.envStore.selectedId,
        projects: this.shellStore.projects,
        pairingBusy: this.isBusy,
        pairingStatus: this.statusMessage,
        compactDetailOpen: this.settingsDetailOpen,
        splitSidebarOpen: this.settingsSidebarOpen,
        onCompactDetailOpenChange: (open: boolean) => {
          this.settingsDetailOpen = open;
        },
        onSelectEnvironment: (id: string) => {
          this.selectEnvironment(id);
          this.switchMainTab("chats");
        },
        onRemoveEnvironment: (id: string) => {
          this.envStore.remove(id);
        },
        onRetryEnvironment: (id: string) => {
          this.runtime().retryEnvironment(id).catch(() => undefined);
        },
        onPair: (input: PairingInput) => {
          this.pair(input);
        },
        onConnectedCloud: () => {
          this.switchMainTab("chats");
        },
      })
    }
    .height("100%")
    .width("100%")
    .backgroundColor(themeStore.p.screen)
  }

  @Builder
  usageBody() {
    Column() {
      Row({ space: 6 }) {
        Button(tr("Limits", "额度限额"))
          .fontSize(12)
          .height(34)
          .borderRadius(12)
          .layoutWeight(1)
          .backgroundColor(this.usageSubTab === "limits" ? themeStore.p.primary : themeStore.p.cardAlt)
          .fontColor(this.usageSubTab === "limits" ? themeStore.p.primaryForeground : themeStore.p.foreground)
          .onClick(() => {
            this.usageSubTab = "limits";
            this.forgeStore.activate("usage", "limits");
          })
        Button(tr("Cost & Tokens", "费用统计"))
          .fontSize(12)
          .height(34)
          .borderRadius(12)
          .layoutWeight(1)
          .backgroundColor(this.usageSubTab === "analytics" ? themeStore.p.primary : themeStore.p.cardAlt)
          .fontColor(this.usageSubTab === "analytics" ? themeStore.p.primaryForeground : themeStore.p.foreground)
          .onClick(() => {
            this.usageSubTab = "analytics";
            this.forgeStore.activate("usage", "analytics");
          })
        Button(
          this.forgeStore.workflows.length > 0
            ? tr(`Runs (${this.forgeStore.workflows.length})`, `任务 (${this.forgeStore.workflows.length})`)
            : tr("Workflows", "工作流"),
        )
          .fontSize(12)
          .height(34)
          .borderRadius(12)
          .layoutWeight(1)
          .backgroundColor(this.usageSubTab === "workflows" ? themeStore.p.primary : themeStore.p.cardAlt)
          .fontColor(this.usageSubTab === "workflows" ? themeStore.p.primaryForeground : themeStore.p.foreground)
          .onClick(() => {
            this.usageSubTab = "workflows";
            this.forgeStore.activate("usage", "workflows");
          })
      }
      .width("100%")
      .padding({ left: 14, right: 14, top: 10, bottom: 8 })

      if (this.usageSubTab === "limits" || this.usageSubTab === "analytics") {
        Column() {
          UsageDashboard({
            usage: this.forgeStore.usage,
            usageList: this.forgeStore.usageList,
            analytics: this.forgeStore.analytics,
            mode: this.usageSubTab === "analytics" ? "analytics" : "limits",
            analyticsDays: this.forgeStore.analyticsDays,
            loading: this.forgeStore.loading,
            errorMessage: this.forgeStore.error ?? "",
            onRefresh: () => {
              this.forgeStore.refresh();
            },
            onSelectDays: (days: number) => {
              this.forgeStore.setAnalyticsDays(days);
            },
          })
        }
        .layoutWeight(1)
        .width("100%")
      } else {
        Column() {
          WorkflowView({ runs: this.forgeStore.workflows })
        }
        .layoutWeight(1)
        .width("100%")
      }
    }
    .width("100%")
    .layoutWeight(1)
    .backgroundColor(themeStore.p.screen)
  }

  @Builder
  overlayLayer() {
    if (this.activeOverlay === "connect") {
      Column() {
        this.overlayHeader("T3 Connect")
        Divider().color(themeStore.p.borderSubtle)
        Scroll() {
          Column({ space: 14 }) {
            T3ConnectScreen({
              cloudStore: this.cloudStore,
              onConnected: () => {
                this.activeOverlay = "none";
                this.mainTab = "chats";
              },
            })
            PairingScreen({
              busy: this.isBusy,
              externalStatus: this.statusMessage,
              onPair: (input: PairingInput) => {
                this.pair(input);
              },
            })
          }
          .width("100%")
          .constraintSize({ maxWidth: 680 })
          .padding({ top: 8, bottom: 24 + breakpointStore.bottomInsetVp })
        }
        .align(Alignment.Top)
        .layoutWeight(1)
        .width("100%")
      }
      .width("100%")
      .height("100%")
      .backgroundColor(themeStore.p.screen)
    } else if (this.activeOverlay === "pair") {
      Column() {
        this.overlayHeader(tr("Pair Locally", "局域网配对"))
        Divider().color(themeStore.p.borderSubtle)
        Scroll() {
          Column() {
            PairingScreen({
              busy: this.isBusy,
              externalStatus: this.statusMessage,
              onPair: (input: PairingInput) => {
                this.pair(input);
              },
            })
          }
          .width("100%")
          .constraintSize({ maxWidth: 680 })
          .padding({ top: 8, bottom: 24 + breakpointStore.bottomInsetVp })
        }
        .align(Alignment.Top)
        .layoutWeight(1)
        .width("100%")
      }
      .width("100%")
      .height("100%")
      .backgroundColor(themeStore.p.screen)
    } else if (this.activeOverlay === "newChat") {
      Column() {
        this.overlayHeader(tr("New Chat", "新建对话"))
        Divider().color(themeStore.p.borderSubtle)
        Column() {
          NewChatSheet({
            projects: this.projects(),
            providers: this.providers(),
            initialProjectId: this.newChatProjectId,
            onCreate: (options: CreateThreadOptions) => {
              this.createThread(options);
            },
            onDismiss: () => {
              this.activeOverlay = "none";
            },
          })
        }
        .width("100%")
        .constraintSize({ maxWidth: 680 })
        .padding({ bottom: breakpointStore.bottomInsetVp })
        .layoutWeight(1)
      }
      .width("100%")
      .height("100%")
      .alignItems(HorizontalAlign.Center)
      .backgroundColor(themeStore.p.screen)
    } else {
      Column() {
        this.overlayHeader(tr("Model & Permissions", "模型与权限"))
        Divider().color(themeStore.p.borderSubtle)
        Column() {
          ModelPickerSheet({
            providers: this.providers(),
            currentProviderInstanceId:
              this.threadStore.view !== null ? this.threadStore.view.modelProviderInstanceId : "",
            currentModelId: this.threadStore.view !== null ? this.threadStore.view.modelId : "",
            currentEffort: this.threadStore.view !== null ? this.threadStore.view.effort : "",
            currentRuntimeMode:
              this.threadStore.view !== null ? this.threadStore.view.runtimeMode : "full-access",
            onSelectModel: (selection: ModelSelectionInput) => {
              this.threadStore.setModel(selection);
            },
            onSelectRuntimeMode: (mode: string) => {
              this.threadStore.setRuntimeMode(mode);
            },
            onClose: () => {
              this.activeOverlay = "none";
            },
          })
        }
        .width("100%")
        .constraintSize({ maxWidth: 680 })
        .padding({ bottom: breakpointStore.bottomInsetVp })
        .layoutWeight(1)
      }
      .width("100%")
      .height("100%")
      .alignItems(HorizontalAlign.Center)
      .backgroundColor(themeStore.p.screen)
    }
  }

  build() {
    Stack() {
      if (this.shouldShowWelcome()) {
        WelcomeScreen({
          onSignIn: () => {
            this.dismissedWelcome = true;
            this.activeOverlay = "connect";
          },
          onPairLocally: () => {
            this.dismissedWelcome = true;
            this.activeOverlay = "pair";
          },
        })
      } else {
        // Keep the main workspace shell mounted underneath overlays AND keep Chats / Settings
        // mounted inside a Stack so Composer drafts, thread scroll, and Settings scroll survive
        // switching tabs, opening sub-pages, or picking a model.
        Column() {
          this.mainHeader()
          Divider().color(themeStore.p.borderSubtle)

          Stack() {
            Column() {
              WorkspaceShell({
                showContentInCompact: this.selectedThreadId.length > 0,
                showInspectorOverlay: this.showInspectorOverlay,
                sidebarOpen: this.sidebarOpen,
                inspectorOpen: this.inspectorOpen,
                dividerColor: themeStore.p.borderSubtle,
                sidebar: (): void => {
                  this.sidebar();
                },
                content: (): void => {
                  this.threadDetailContent();
                },
                inspector: (): void => {
                  this.inspector();
                },
              })
            }
            .height("100%")
            .width("100%")
            .visibility(this.mainTab === "chats" ? Visibility.Visible : Visibility.None)

            if (this.settingsMounted) {
              Column() {
                this.settingsBody()
              }
              .height("100%")
              .width("100%")
              .visibility(this.mainTab === "settings" ? Visibility.Visible : Visibility.None)
            }

            if (this.mainTab === "prs") {
              Column() {
                Column() {
                  PullRequestList({
                    pullRequests: this.forgeStore.pullRequests,
                    onSelect: (_id: string) => {
                      this.forgeStore.refresh();
                    },
                  })
                }
                .width("100%")
                .constraintSize({ maxWidth: 880 })
                .layoutWeight(1)
              }
              .height("100%")
              .width("100%")
              .alignItems(HorizontalAlign.Center)
              .backgroundColor(themeStore.p.screen)
              .transition(TransitionEffect.OPACITY.animation({ duration: 150, curve: Curve.EaseOut }))
            }

            if (this.mainTab === "issues") {
              Column() {
                Column() {
                  IssueList({
                    issues: this.forgeStore.issues,
                    onSelect: (_id: string) => {
                      this.forgeStore.refresh();
                    },
                  })
                }
                .width("100%")
                .constraintSize({ maxWidth: 880 })
                .layoutWeight(1)
              }
              .height("100%")
              .width("100%")
              .alignItems(HorizontalAlign.Center)
              .backgroundColor(themeStore.p.screen)
              .transition(TransitionEffect.OPACITY.animation({ duration: 150, curve: Curve.EaseOut }))
            }

            if (this.mainTab === "usage") {
              Column() {
                Column() {
                  this.usageBody()
                }
                .width("100%")
                .constraintSize({ maxWidth: 880 })
                .layoutWeight(1)
              }
              .height("100%")
              .width("100%")
              .alignItems(HorizontalAlign.Center)
              .backgroundColor(themeStore.p.screen)
              .transition(TransitionEffect.OPACITY.animation({ duration: 150, curve: Curve.EaseOut }))
            }
          }
          .layoutWeight(1)
          .width("100%")
          .clip(true)

          if (breakpointStore.isCompact && !this.inCompactThreadDetail()) {
            this.bottomTabBar()
          }
        }
        .width("100%")
        .height("100%")
        .backgroundColor(themeStore.p.screen)

        if (this.activeOverlay !== "none") {
          Column() {
            this.overlayLayer()
          }
          .width("100%")
          .height("100%")
          .backgroundColor(themeStore.p.screen)
          .transition(
            TransitionEffect.move(TransitionEdge.BOTTOM)
              .combine(TransitionEffect.OPACITY)
              .animation({ duration: 220, curve: Curve.FastOutSlowIn }),
          )
        }
      }
      if (this.lightboxUrl.length > 0) {
        ImageLightbox({
          imageUrl: this.lightboxUrl,
          caption: this.lightboxCaption,
          onClose: () => {
            this.lightboxUrl = "";
            this.lightboxCaption = "";
          },
        })
      }
    }
    .width("100%")
    .height("100%")
    .backgroundColor(this.shouldShowWelcome() || this.lightboxUrl.length > 0 ? "#000000" : themeStore.p.screen)
    .onAreaChange((_oldArea: Area, newArea: Area) => {
      const w = Number(newArea.width);
      if (w > 0) {
        breakpointStore.update(w);
        const nowExpanded = breakpointStore.isExpanded;
        if (nowExpanded && !this.wasExpanded && this.mainTab === "chats" && this.envStore.selectedId.length > 0) {
          this.ensureWorkspaceBound(this.inspectorTab);
        }
        this.wasExpanded = nowExpanded;
      }
    })
  }
}
