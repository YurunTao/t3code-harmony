/**
 * Official Searchable Settings Hub matching `apps/mobile-nitro/src/features/settings/SettingsScreen.tsx`.
 *
 * Layout:
 *  - Tablet / Foldable (`!breakpointStore.isCompact`): 2-pane Master-Detail split (`300vp` left rail
 *    with search & all 5 official groups + right centered detail canvas up to `720vp`).
 *  - Compact Phone (`breakpointStore.isCompact`): Root grouped list with search -> tap any row to
 *    open its detail sub-page with a clean `← Settings` header.
 */

import {
  activeLanguage,
  CloudStore,
  localizeThemeLabel,
  preferencesStore,
  ServerSettingsStore,
  themeStore,
  tr,
  type EnvironmentSummary,
  type PairingInput,
  type ProjectRow,
} from "t3runtime";
import { breakpointStore } from "uikit";
import {
  ChatSettingsPage,
  GeneralSettingsPage,
  KeyboardSettingsPage,
  NavigationTabsSettingsPage,
  NotificationsSettingsPage,
  ThreadRowsSettingsPage,
  VoiceSettingsPage,
} from "./ClientPreferencePages.ets";
import { EnvironmentList } from "./EnvironmentList.ets";
import { PairingScreen } from "./PairingScreen.ets";
import { SettingsNavRow, SettingsNote, SettingsSection } from "./SettingsControls.ets";
import {
  AboutSettingsPage,
  ArchiveSettingsPage,
  LabsSettingsPage,
  MaintenanceSettingsPage,
  McpToolsSettingsPage,
  ProjectsSettingsPage,
  ProvidersSettingsPage,
  ScheduledTasksSettingsPage,
  SourceControlSettingsPage,
  ThreadsServerSettingsPage,
  WorktreesSettingsPage,
} from "./ServerSettingsPages.ets";
import { T3ConnectScreen } from "./T3ConnectScreen.ets";
import { ThemeSettings } from "./ThemeSettings.ets";

export type SettingsPageId =
  | ""
  | "account"
  | "environments"
  | "notifications"
  | "general"
  | "appearance"
  | "thread-rows"
  | "navigation-tabs"
  | "chat"
  | "keyboard"
  | "voice"
  | "providers"
  | "threads"
  | "scheduled-tasks"
  | "mcp-tools"
  | "projects"
  | "source-control"
  | "worktrees"
  | "maintenance"
  | "labs"
  | "archive"
  | "about";

interface SettingsMenuItem {
  readonly id: SettingsPageId;
  readonly group: string;
  readonly icon: string;
  readonly enTitle: string;
  readonly zhTitle: string;
  readonly keywords: string;
  readonly requiresServer: boolean;
}

interface SettingsDisplayItem {
  readonly id: SettingsPageId;
  readonly icon: string;
  readonly title: string;
}

interface SettingsGroupBucket {
  readonly groupKey: string;
  readonly groupTitle: string;
  readonly items: SettingsDisplayItem[];
}

const MENU_ITEMS: SettingsMenuItem[] = [
  // Connections
  {
    id: "account",
    group: "Connections",
    icon: "👤",
    enTitle: "T3 Account",
    zhTitle: "T3 账号",
    keywords: "account t3 connect google github email login sign in sign out clerk cloud 账号 登录 谷歌 云端",
    requiresServer: false,
  },
  {
    id: "environments",
    group: "Connections",
    icon: "💻",
    enTitle: "Environments",
    zhTitle: "连接环境",
    keywords: "environments servers pair local lan tailscale qr host code 环境 服务器 配对 扫码 电脑",
    requiresServer: false,
  },
  {
    id: "notifications",
    group: "Connections",
    icon: "🔔",
    enTitle: "Notifications",
    zhTitle: "通知提醒",
    keywords: "notifications push alerts sound live activity banner 通知 提醒 声音 推送",
    requiresServer: false,
  },

  // Preferences
  {
    id: "general",
    group: "Preferences",
    icon: "⚙",
    enTitle: "General",
    zhTitle: "通用",
    keywords: "general language locale project grouping working section confirm timestamp 通用 语言 分组 确认 时间",
    requiresServer: false,
  },
  {
    id: "appearance",
    group: "Preferences",
    icon: "🎨",
    enTitle: "Appearance",
    zhTitle: "外观与主题",
    keywords: "appearance theme dark light color font size code diff terminal tool calls zen usage math 外观 主题 深色 浅色 字体 终端 工具",
    requiresServer: false,
  },
  {
    id: "thread-rows",
    group: "Preferences",
    icon: "☰",
    enTitle: "Thread rows",
    zhTitle: "会话列表行样式",
    keywords: "thread rows list layout density height branch monogram model pr 会话列表 行高 密度 标签 分支",
    requiresServer: false,
  },
  {
    id: "navigation-tabs",
    group: "Preferences",
    icon: "▤",
    enTitle: "Navigation tabs",
    zhTitle: "导航栏标签",
    keywords: "navigation tabs bottom bar order hide reorder 导航栏 底部标签 排序 隐藏",
    requiresServer: false,
  },
  {
    id: "chat",
    group: "Preferences",
    icon: "💬",
    enTitle: "Chat",
    zhTitle: "对话交互",
    keywords: "chat follow-up queue steer attachments resize image haptics vibration effort width 聊天 队列 引导 附件 图片 震动 宽度",
    requiresServer: false,
  },
  {
    id: "keyboard",
    group: "Preferences",
    icon: "⌨",
    enTitle: "Keyboard",
    zhTitle: "键盘与快捷键",
    keywords: "keyboard return enter send newline shortcuts hardware 键盘 回车 发送 换行 快捷键",
    requiresServer: false,
  },
  {
    id: "voice",
    group: "Preferences",
    icon: "🎙",
    enTitle: "Voice",
    zhTitle: "语音与朗读",
    keywords: "voice microphone dictation transcription speech read aloud vocabulary 语音 麦克风 听写 朗读 词汇",
    requiresServer: false,
  },

  // Agents
  {
    id: "providers",
    group: "Agents",
    icon: "🤖",
    enTitle: "Providers",
    zhTitle: "模型提供商",
    keywords: "providers codex claude gemini antigravity opencode grok auth sign in 模型 提供商 账号 授权",
    requiresServer: true,
  },
  {
    id: "threads",
    group: "Agents",
    icon: "⚡",
    enTitle: "Threads",
    zhTitle: "服务端会话策略",
    keywords: "threads default workspace permissions streaming browser auto-settle usage limits resume snooze 线程 默认权限 流式 自动归档",
    requiresServer: true,
  },
  {
    id: "scheduled-tasks",
    group: "Agents",
    icon: "⏰",
    enTitle: "Scheduled tasks",
    zhTitle: "定时任务",
    keywords: "scheduled tasks automations cron daily interval webhook 定时任务 自动化 计划任务",
    requiresServer: true,
  },
  {
    id: "mcp-tools",
    group: "Agents",
    icon: "🧩",
    enTitle: "MCP & Tools",
    zhTitle: "MCP 与工具",
    keywords: "mcp gateway servers tools skills plugins 工具 技能 插件",
    requiresServer: true,
  },

  // Code
  {
    id: "projects",
    group: "Code",
    icon: "📁",
    enTitle: "Projects",
    zhTitle: "项目管理",
    keywords: "projects folders checkouts add rename pin remove 项目 目录 工作区",
    requiresServer: true,
  },
  {
    id: "source-control",
    group: "Code",
    icon: "⎇",
    enTitle: "Source control & issues",
    zhTitle: "源码管理与议题",
    keywords: "source control git pull requests merge squash rebase credits auto pull ghq clone review guide 版本控制 合并 拉取 克隆",
    requiresServer: true,
  },
  {
    id: "worktrees",
    group: "Code",
    icon: "🌿",
    enTitle: "Worktrees",
    zhTitle: "工作树 (Worktrees)",
    keywords: "worktrees branch naming prefix semantic custom submodules origin remote 工作树 分支命名 前缀 子模块",
    requiresServer: true,
  },

  // System
  {
    id: "maintenance",
    group: "System",
    icon: "🛠",
    enTitle: "Maintenance",
    zhTitle: "维护与运行",
    keywords: "maintenance updates restart keep awake device approval preview tunnel 维护 更新 重启 防休眠 隧道 审批",
    requiresServer: true,
  },
  {
    id: "labs",
    group: "System",
    icon: "⚗",
    enTitle: "Labs",
    zhTitle: "实验室",
    keywords: "labs beta experimental boring sidebar thread groups fast worktree compaction workflows feedback 实验 测试 功能",
    requiresServer: false,
  },
  {
    id: "archive",
    group: "System",
    icon: "📦",
    enTitle: "Archive",
    zhTitle: "已归档会话",
    keywords: "archive archived threads restore unarchive delete 归档 恢复 已归档",
    requiresServer: true,
  },
  {
    id: "about",
    group: "System",
    icon: "ⓘ",
    enTitle: "About",
    zhTitle: "关于与诊断",
    keywords: "about version storage cache clear diagnostics log licenses legal privacy 关于 版本 缓存 存储 诊断 许可证 隐私",
    requiresServer: false,
  },
];

const GROUP_ORDER: string[] = ["Connections", "Preferences", "Agents", "Code", "System"];

function localizedGroupTitle(group: string): string {
  if (group === "Connections") return tr("Connections", "连接");
  if (group === "Preferences") return tr("Preferences", "偏好设置");
  if (group === "Agents") return tr("Agents", "智能体");
  if (group === "Code") return tr("Code", "代码仓库");
  if (group === "System") return tr("System", "系统");
  return group;
}

function languageBadgeLabel(code: string): string {
  if (code === "zh-CN") return "简体中文";
  if (code === "en") return "English";
  if (code === "ja") return "日本語";
  if (code === "ko") return "한국어";
  return tr("System", "跟随系统");
}

@ComponentV2
export struct SettingsHub {
  @Param cloudStore: CloudStore = new CloudStore();
  @Param serverStore: ServerSettingsStore = new ServerSettingsStore();
  @Param environments: EnvironmentSummary[] = [];
  @Param selectedEnvironmentId: string = "";
  @Param projects: ProjectRow[] = [];
  @Param pairingBusy: boolean = false;
  @Param pairingStatus: string = "";
  @Param compactDetailOpen: boolean = false;
  @Param splitSidebarOpen: boolean = true;
  @Event onCompactDetailOpenChange: (open: boolean) => void = (): void => {};
  @Event onSelectEnvironment: (id: string) => void = (): void => {};
  @Event onRemoveEnvironment: (id: string) => void = (): void => {};
  @Event onRetryEnvironment: (id: string) => void = (): void => {};
  @Event onPair: (input: PairingInput) => void = (): void => {};
  @Event onConnectedCloud: () => void = (): void => {};

  @Local searchQuery: string = "";
  @Local activePage: SettingsPageId = "appearance";

  aboutToDisappear(): void {
    this.serverStore.stopScheduledTasksWatch();
  }

  private resolvedPage(): SettingsPageId {
    return this.activePage.length > 0 ? this.activePage : "appearance";
  }

  private openPage(id: SettingsPageId): void {
    this.activePage = id;
    this.onCompactDetailOpenChange(true);
    if (id === "scheduled-tasks") {
      this.serverStore.ensureScheduledTasksWatch();
    } else {
      this.serverStore.stopScheduledTasksWatch();
    }
    if (id === "archive") {
      this.serverStore.refreshArchivedThreads();
    } else if (id === "about") {
      this.serverStore.refreshCacheAndDiagnostics();
    } else if (
      id === "providers" ||
      id === "threads" ||
      id === "mcp-tools" ||
      id === "source-control" ||
      id === "worktrees" ||
      id === "maintenance" ||
      id === "labs"
    ) {
      if (this.serverStore.settings === null && this.serverStore.environmentId.length > 0) {
        this.serverStore.refreshSettings();
      }
    }
  }

  private pageTitle(id: SettingsPageId): string {
    for (let i = 0; i < MENU_ITEMS.length; i++) {
      if (MENU_ITEMS[i].id === id) {
        return tr(MENU_ITEMS[i].enTitle, MENU_ITEMS[i].zhTitle);
      }
    }
    return tr("Settings", "设置");
  }

  private detailBadge(id: SettingsPageId): string {
    if (id === "account") {
      return this.cloudStore.account !== null
        ? this.cloudStore.account.email.length > 0
          ? this.cloudStore.account.email
          : tr("Signed in", "已登录")
        : tr("Sign in", "去登录");
    }
    if (id === "environments") {
      return `${this.environments.length}`;
    }
    if (id === "general") {
      return languageBadgeLabel(preferencesStore.language);
    }
    if (id === "appearance") {
      for (let i = 0; i < themeStore.options.length; i++) {
        if (themeStore.options[i].id === themeStore.themeId) {
          return localizeThemeLabel(themeStore.options[i].id, themeStore.options[i].label);
        }
      }
      return themeStore.themeId;
    }
    if (id === "providers" && this.serverStore.settings !== null) {
      return `${this.serverStore.settings.providers.length}`;
    }
    if (id === "scheduled-tasks" && this.serverStore.scheduledTasks.length > 0) {
      return `${this.serverStore.scheduledTasks.length}`;
    }
    if (id === "projects" && this.projects.length > 0) {
      return `${this.projects.length}`;
    }
    if (id === "about") {
      return "v1.0.0";
    }
    return "";
  }

  @Computed
  get filteredGroups(): SettingsGroupBucket[] {
    const _lang = activeLanguage();
    const q = this.searchQuery.trim().toLowerCase();
    const out: SettingsGroupBucket[] = [];
    for (let g = 0; g < GROUP_ORDER.length; g++) {
      const groupName = GROUP_ORDER[g];
      const groupTitle = localizedGroupTitle(groupName);
      const matched: SettingsDisplayItem[] = [];
      for (let i = 0; i < MENU_ITEMS.length; i++) {
        const item = MENU_ITEMS[i];
        if (item.group !== groupName) continue;
        const localizedTitle = tr(item.enTitle, item.zhTitle);
        if (
          q.length === 0 ||
          item.enTitle.toLowerCase().includes(q) ||
          item.zhTitle.toLowerCase().includes(q) ||
          item.keywords.toLowerCase().includes(q) ||
          groupName.toLowerCase().includes(q) ||
          groupTitle.toLowerCase().includes(q)
        ) {
          matched.push({
            id: item.id,
            icon: item.icon,
            title: localizedTitle,
          });
        }
      }
      if (matched.length > 0) {
        out.push({ groupKey: groupName, groupTitle, items: matched });
      }
    }
    if (_lang.length < 0) {
      return out;
    }
    return out;
  }

  @Builder
  menuRail(isSplit: boolean) {
    Column({ space: 0 }) {
      // Search bar
      Row() {
        TextInput({ placeholder: tr("Search settings…", "搜索设置项…"), text: this.searchQuery })
          .width("100%")
          .height(36)
          .fontSize(14)
          .borderRadius(12)
          .backgroundColor(themeStore.p.inputBackground)
          .fontColor(themeStore.p.foreground)
          .placeholderColor(themeStore.p.placeholder)
          .onChange((v: string) => {
            this.searchQuery = v;
          })
      }
      .width("100%")
      .padding({ left: 12, right: 12, top: 10, bottom: 8 })

      Scroll() {
        Column({ space: 16 }) {
          if (this.filteredGroups.length === 0) {
            SettingsNote({
              text: tr(
                `No settings match "${this.searchQuery.trim()}".`,
                `未找到匹配「${this.searchQuery.trim()}」的设置项。`,
              ),
            })
          } else {
            ForEach(
              this.filteredGroups,
              (bucket: SettingsGroupBucket) => {
                SettingsSection({
                  title: bucket.groupTitle,
                }) {
                  ForEach(
                    bucket.items,
                    (item: SettingsDisplayItem, idx: number) => {
                      SettingsNavRow({
                        icon: item.icon,
                        title: item.title,
                        detail: this.detailBadge(item.id),
                        selected: isSplit && this.resolvedPage() === item.id,
                        disabled: false,
                        showChevron: !isSplit,
                        showDivider: idx < bucket.items.length - 1,
                        onTap: () => {
                          this.openPage(item.id);
                        },
                      })
                    },
                    (item: SettingsDisplayItem) =>
                      `${item.id}-${item.title}-${isSplit && this.resolvedPage() === item.id ? 1 : 0}-${this.detailBadge(item.id)}`,
                  )
                }
              },
              (bucket: SettingsGroupBucket) =>
                `${bucket.groupKey}-${bucket.groupTitle}-${bucket.items.length}-${this.searchQuery}-${activeLanguage()}`,
            )
          }
        }
        .width("100%")
        .padding({
          left: 12,
          right: 12,
          top: 4,
          bottom: 28 + (breakpointStore.isCompact ? 0 : breakpointStore.bottomInsetVp),
        })
      }
      .align(Alignment.Top)
      .layoutWeight(1)
      .width("100%")
    }
    .width("100%")
    .height("100%")
    .backgroundColor(isSplit ? themeStore.p.drawer : themeStore.p.screen)
  }

  @Builder
  detailCanvas(showBackBar: boolean) {
    Column({ space: 0 }) {
      // Detail header
      Row({ space: 10 }) {
        if (showBackBar) {
          Button(tr("← Settings", "← 设置"))
            .fontSize(13)
            .fontWeight(FontWeight.Medium)
            .height(32)
            .padding({ left: 10, right: 10, top: 0, bottom: 0 })
            .borderRadius(12)
            .backgroundColor(themeStore.p.cardAlt)
            .fontColor(themeStore.p.foreground)
            .onClick(() => {
              this.onCompactDetailOpenChange(false);
              this.serverStore.stopScheduledTasksWatch();
            })
        }

        Text(this.pageTitle(this.resolvedPage()))
          .fontSize(18)
          .fontWeight(FontWeight.Bold)
          .fontColor(themeStore.p.foreground)
          .layoutWeight(1)

        if (this.serverStore.saving) {
          Text(tr("Saving…", "保存中…"))
            .fontSize(12)
            .fontColor(themeStore.p.primary)
        }
      }
      .width("100%")
      .padding({ left: 16, right: 16, top: 10, bottom: 10 })
      .backgroundColor(themeStore.p.screen)

      Divider().color(themeStore.p.borderSubtle)

      Scroll() {
        Column({ space: 14 }) {
          if (this.serverStore.error.length > 0) {
            SettingsNote({ text: this.serverStore.error, tone: "danger" })
          } else if (this.serverStore.statusMessage.length > 0) {
            SettingsNote({ text: this.serverStore.statusMessage, tone: "success" })
          }

          if (this.resolvedPage() === "account") {
            T3ConnectScreen({
              cloudStore: this.cloudStore,
              onConnected: () => {
                this.onConnectedCloud();
              },
            })
          } else if (this.resolvedPage() === "environments") {
            Column({ space: 16 }) {
              EnvironmentList({
                environments: this.environments,
                selectedId: this.selectedEnvironmentId,
                onSelect: (id: string) => {
                  this.onSelectEnvironment(id);
                },
                onRemove: (id: string) => {
                  this.onRemoveEnvironment(id);
                },
                onRetry: (id: string) => {
                  this.onRetryEnvironment(id);
                },
              })
              PairingScreen({
                busy: this.pairingBusy,
                externalStatus: this.pairingStatus,
                onPair: (input: PairingInput) => {
                  this.onPair(input);
                },
              })
            }
            .width("100%")
          } else if (this.resolvedPage() === "notifications") {
            NotificationsSettingsPage({
              signedInCloud: this.cloudStore.account !== null,
              onOpenConnect: () => {
                this.openPage("account");
              },
            })
          } else if (this.resolvedPage() === "general") {
            GeneralSettingsPage()
          } else if (this.resolvedPage() === "appearance") {
            ThemeSettings()
          } else if (this.resolvedPage() === "thread-rows") {
            ThreadRowsSettingsPage()
          } else if (this.resolvedPage() === "navigation-tabs") {
            NavigationTabsSettingsPage()
          } else if (this.resolvedPage() === "chat") {
            ChatSettingsPage()
          } else if (this.resolvedPage() === "keyboard") {
            KeyboardSettingsPage()
          } else if (this.resolvedPage() === "voice") {
            VoiceSettingsPage()
          } else if (this.resolvedPage() === "providers") {
            ProvidersSettingsPage({ serverStore: this.serverStore })
          } else if (this.resolvedPage() === "threads") {
            ThreadsServerSettingsPage({ serverStore: this.serverStore })
          } else if (this.resolvedPage() === "scheduled-tasks") {
            ScheduledTasksSettingsPage({ serverStore: this.serverStore, projects: this.projects })
          } else if (this.resolvedPage() === "mcp-tools") {
            McpToolsSettingsPage({ serverStore: this.serverStore })
          } else if (this.resolvedPage() === "projects") {
            ProjectsSettingsPage({ serverStore: this.serverStore, projects: this.projects })
          } else if (this.resolvedPage() === "source-control") {
            SourceControlSettingsPage({ serverStore: this.serverStore })
          } else if (this.resolvedPage() === "worktrees") {
            WorktreesSettingsPage({ serverStore: this.serverStore })
          } else if (this.resolvedPage() === "maintenance") {
            MaintenanceSettingsPage({ serverStore: this.serverStore })
          } else if (this.resolvedPage() === "labs") {
            LabsSettingsPage({ serverStore: this.serverStore })
          } else if (this.resolvedPage() === "archive") {
            ArchiveSettingsPage({ serverStore: this.serverStore })
          } else {
            AboutSettingsPage({ serverStore: this.serverStore, environments: this.environments })
          }
        }
        .width("100%")
        .constraintSize({ maxWidth: 720 })
        .padding({
          left: 16,
          right: 16,
          top: 14,
          bottom: 36 + (breakpointStore.isCompact ? 0 : breakpointStore.bottomInsetVp),
        })
      }
      .align(Alignment.Top)
      .layoutWeight(1)
      .width("100%")
      .backgroundColor(themeStore.p.screen)
    }
    .width("100%")
    .height("100%")
    .backgroundColor(themeStore.p.screen)
  }

  build() {
    if (breakpointStore.isCompact) {
      // Keep `menuRail` mounted inside Stack so scroll position & search query survive opening/closing sub-pages!
      Stack() {
        Column() {
          this.menuRail(false)
        }
        .width("100%")
        .height("100%")
        .visibility(this.compactDetailOpen ? Visibility.Hidden : Visibility.Visible)

        if (this.compactDetailOpen) {
          Column() {
            this.detailCanvas(true)
          }
          .width("100%")
          .height("100%")
          .transition(
            TransitionEffect.move(TransitionEdge.END)
              .combine(TransitionEffect.OPACITY)
              .animation({ duration: 220, curve: Curve.FastOutSlowIn }),
          )
        }
      }
      .width("100%")
      .height("100%")
      .clip(true)
    } else {
      Row({ space: 0 }) {
        Column() {
          Column() {
            this.menuRail(true)
          }
          .width(breakpointStore.isExpanded ? 316 : 272)
          .height("100%")
        }
        .width(this.splitSidebarOpen ? (breakpointStore.isExpanded ? 316 : 272) : 0)
        .height("100%")
        .alignItems(HorizontalAlign.End)
        .opacity(this.splitSidebarOpen ? 1 : 0)
        .clip(true)
        .hitTestBehavior(this.splitSidebarOpen ? HitTestMode.Default : HitTestMode.None)
        .animation({ duration: 220, curve: Curve.FastOutSlowIn })

        if (this.splitSidebarOpen) {
          Divider()
            .vertical(true)
            .height("100%")
            .color(themeStore.p.borderSubtle)
        }

        Column() {
          this.detailCanvas(false)
        }
        .layoutWeight(1)
        .height("100%")
      }
      .width("100%")
      .height("100%")
      .backgroundColor(themeStore.p.screen)
    }
  }
}
