/**
 * Client-side Settings Pages matching `apps/mobile-nitro/src/features/settings/`:
 *  - NotificationsSettingsPage
 *  - GeneralSettingsPage
 *  - ThreadRowsSettingsPage
 *  - NavigationTabsSettingsPage
 *  - ChatSettingsPage
 *  - KeyboardSettingsPage
 *  - VoiceSettingsPage
 */

import {
  activeLanguage,
  hapticsManager,
  preferencesStore,
  themeStore,
  tr,
  type NavTabId,
} from "t3runtime";
import {
  SettingsChoiceRow,
  SettingsNote,
  SettingsSection,
  SettingsToggleRow,
} from "./SettingsControls.ets";

interface ShortcutEntry {
  readonly en: string;
  readonly zh: string;
  readonly keys: string;
}

const KEYBOARD_SHORTCUTS: ShortcutEntry[] = [
  { en: "Command palette", zh: "命令面板", keys: "⌘K / Ctrl+K" },
  { en: "New thread", zh: "新建会话", keys: "⌘N / Ctrl+N" },
  { en: "Back", zh: "返回", keys: "⌘[ / Alt+←" },
  { en: "Jump to thread", zh: "切换会话", keys: "⌘1–9" },
  { en: "Open files", zh: "打开文件浏览", keys: "⇧⌘F" },
  { en: "Open terminal", zh: "打开远程终端", keys: "⇧⌘T" },
  { en: "Review changes", zh: "查看变更 Diff", keys: "⇧⌘R" },
  { en: "Copy PR link or thread", zh: "复制 PR 链接或会话", keys: "⇧⌘C" },
  { en: "Next machine", zh: "切换下一台主机", keys: "⇧⌘H" },
];

interface NavTabRowView {
  readonly tab: NavTabId;
  readonly index: number;
  readonly hidden: boolean;
  readonly label: string;
  readonly icon: string;
  readonly canMoveUp: boolean;
  readonly canMoveDown: boolean;
  readonly showDivider: boolean;
}

function navTabLabel(tab: NavTabId): string {
  if (tab === "chats") return tr("Chats", "对话");
  if (tab === "prs") return tr("Pull Requests", "拉取请求 (PR)");
  if (tab === "issues") return tr("Issues", "议题 (Issues)");
  return tr("Usage & Runs", "用量与任务");
}

function navTabIcon(tab: NavTabId): string {
  if (tab === "chats") return "💬";
  if (tab === "prs") return "⎇";
  if (tab === "issues") return "◎";
  return "◔";
}

@ComponentV2
export struct NotificationsSettingsPage {
  @Param signedInCloud: boolean = false;
  @Event onOpenConnect: () => void = (): void => {};

  build() {
    Column({ space: 16 }) {
      SettingsSection({
        title: tr("Agent activity", "智能体动态")
      }) {
          SettingsToggleRow({
            title: tr("Device Notifications", "设备通知"),
            description: tr(
              "Approvals, questions, and finished work from every environment on your account.",
              "接收账号下所有环境的审批请求、提问与任务完成提醒。",
            ),
            value: preferencesStore.deviceNotificationsEnabled,
            onChange: (v: boolean) => {
              preferencesStore.deviceNotificationsEnabled = v;
              preferencesStore.persist();
            },
          })
          SettingsToggleRow({
            title: tr("Only when a thread needs you", "仅在需要我介入时提醒"),
            description: tr(
              "Approvals, questions, and failures. Finished turns stay quiet.",
              "仅在审批、提问或失败时提醒；普通完成保持静音。",
            ),
            value: preferencesStore.notificationsOnlyWhenNeeded,
            onChange: (v: boolean) => {
              preferencesStore.notificationsOnlyWhenNeeded = v;
              preferencesStore.persist();
            },
          })
          SettingsToggleRow({
            title: tr("Ongoing Agent Activity", "进行中任务实况窗"),
            description: tr(
              "Show running agents and pending approvals in an ongoing Live View notification.",
              "在实况窗/常驻通知中展示运行中的智能体与待处理审批。",
            ),
            value: preferencesStore.liveActivitiesEnabled,
            onChange: (v: boolean) => {
              preferencesStore.liveActivitiesEnabled = v;
              preferencesStore.persist();
            },
          })
          SettingsToggleRow({
            title: tr("In-app banners", "应用内横幅"),
            description: tr(
              "Show non-intrusive status banners inside T3 Code when another thread finishes.",
              "其他会话完成时在应用内展示轻量横幅提示。",
            ),
            value: preferencesStore.inAppNotificationsEnabled,
            showDivider: false,
            onChange: (v: boolean) => {
              preferencesStore.inAppNotificationsEnabled = v;
              preferencesStore.persist();
            },
          })
        }

      SettingsSection({
        title: tr("Alert style", "提醒方式")
      }) {
          SettingsChoiceRow({
            title: tr("Off", "关闭"),
            selected: preferencesStore.notificationMode === "off",
            onSelect: () => {
              preferencesStore.notificationMode = "off";
              preferencesStore.persist();
            },
          })
          SettingsChoiceRow({
            title: tr("Notifications only", "仅通知"),
            selected: preferencesStore.notificationMode === "notifications",
            onSelect: () => {
              preferencesStore.notificationMode = "notifications";
              preferencesStore.persist();
            },
          })
          SettingsChoiceRow({
            title: tr("Sound only", "仅提示音"),
            selected: preferencesStore.notificationMode === "sound",
            onSelect: () => {
              preferencesStore.notificationMode = "sound";
              preferencesStore.persist();
            },
          })
          SettingsChoiceRow({
            title: tr("Notifications and sound", "通知并响铃"),
            selected: preferencesStore.notificationMode === "notifications-and-sound",
            showDivider: false,
            onSelect: () => {
              preferencesStore.notificationMode = "notifications-and-sound";
              preferencesStore.persist();
            },
          })
        }

      if (!this.signedInCloud) {
        Column({ space: 10 }) {
          SettingsNote({
            text: tr(
              "Sign in to T3 Connect so the managed relay can deliver background alerts to this HarmonyOS device.",
              "登录 T3 Connect 后，云端中继即可向当前鸿蒙设备推送后台任务提醒。",
            ),
          })
          Button(tr("Sign in to T3 Connect", "登录 T3 Connect"))
            .fontSize(14)
            .fontWeight(FontWeight.Medium)
            .width("100%")
            .height(42)
            .borderRadius(14)
            .backgroundColor(themeStore.p.primary)
            .fontColor(themeStore.p.primaryForeground)
            .onClick(() => {
              this.onOpenConnect();
            })
        }
        .width("100%")
      }
    }
    .width("100%")
  }
}

@ComponentV2
export struct GeneralSettingsPage {
  build() {
    Column({ space: 16 }) {
      // Explicit rows (not static ForEach) so @Trace preferencesStore.language re-renders immediately!
      SettingsSection({
        title: tr("Language", "界面语言"),
        footer: tr(
          "Switches the interface language immediately on this device.",
          "切换后立即更新当前设备上的界面语言。",
        ),
      }) {
          SettingsChoiceRow({
            title: tr("System default", "跟随系统"),
            selected: preferencesStore.language === "system",
            onSelect: () => {
              preferencesStore.language = "system";
              preferencesStore.persist();
            },
          })
          SettingsChoiceRow({
            title: "English",
            selected: preferencesStore.language === "en",
            onSelect: () => {
              preferencesStore.language = "en";
              preferencesStore.persist();
            },
          })
          SettingsChoiceRow({
            title: "简体中文",
            selected: preferencesStore.language === "zh-CN",
            onSelect: () => {
              preferencesStore.language = "zh-CN";
              preferencesStore.persist();
            },
          })
          SettingsChoiceRow({
            title: "日本語",
            selected: preferencesStore.language === "ja",
            onSelect: () => {
              preferencesStore.language = "ja";
              preferencesStore.persist();
            },
          })
          SettingsChoiceRow({
            title: "한국어",
            selected: preferencesStore.language === "ko",
            showDivider: false,
            onSelect: () => {
              preferencesStore.language = "ko";
              preferencesStore.persist();
            },
          })
        }

      SettingsSection({
        title: tr("Project grouping", "项目分组"),
        footer: tr(
          "Controls how projects across checkouts are grouped in Sidebar and Settings → Projects.",
          "控制侧边栏与「设置 → 项目」中多工作区的归类方式。",
        ),
      }) {
          SettingsChoiceRow({
            title: tr("Group by repository", "按仓库分组"),
            description: tr("Matching repositories appear as one project.", "同一 Git 仓库合并为一个项目。"),
            selected: preferencesStore.projectGroupingMode === "repository",
            onSelect: () => {
              preferencesStore.projectGroupingMode = "repository";
              preferencesStore.persist();
            },
          })
          SettingsChoiceRow({
            title: tr("Group by repository path", "按仓库路径分组"),
            description: tr("Keep monorepo paths separate.", "Monorepo 下不同子路径分开展示。"),
            selected: preferencesStore.projectGroupingMode === "repository_path",
            onSelect: () => {
              preferencesStore.projectGroupingMode = "repository_path";
              preferencesStore.persist();
            },
          })
          SettingsChoiceRow({
            title: tr("Keep separate", "保持独立"),
            description: tr("Show every workspace as its own project.", "每个工作目录作为独立项目展示。"),
            selected: preferencesStore.projectGroupingMode === "separate",
            showDivider: false,
            onSelect: () => {
              preferencesStore.projectGroupingMode = "separate";
              preferencesStore.persist();
            },
          })
        }

      SettingsSection({
        title: tr("Sidebar & New threads", "侧边栏与新建会话"),
        footer: tr(
          "Fold actively running threads into a dedicated Working section at the top of the thread list.",
          "将正在运行或等待审批的会话置顶归类到「运行中」专属分区。",
        ),
      }) {
          SettingsToggleRow({
            title: tr("Working section", "「运行中」置顶分区"),
            description: tr(
              "Keep working and awaiting-input threads pinned in a top Working section.",
              "在会话列表顶部固定显示运行中与待处理的会话。",
            ),
            value: preferencesStore.workingShelfEnabled,
            onChange: (v: boolean) => {
              preferencesStore.workingShelfEnabled = v;
              preferencesStore.persist();
            },
          })
          SettingsToggleRow({
            title: tr("Use last project", "记住上次使用的项目"),
            description: tr(
              "Start new threads in the last project you used on this device.",
              "新建会话时默认选中上次在此设备使用的项目。",
            ),
            value: preferencesStore.useLastProjectForNewThreads,
            showDivider: false,
            onChange: (v: boolean) => {
              preferencesStore.useLastProjectForNewThreads = v;
              preferencesStore.persist();
            },
          })
        }

      SettingsSection({
        title: tr("Timestamp format", "时间格式"),
      }) {
          SettingsChoiceRow({
            title: tr("Locale default", "跟随地区默认"),
            selected: preferencesStore.timestampFormat === "locale",
            onSelect: () => {
              preferencesStore.timestampFormat = "locale";
              preferencesStore.persist();
            },
          })
          SettingsChoiceRow({
            title: tr("12-hour", "12 小时制"),
            selected: preferencesStore.timestampFormat === "12-hour",
            onSelect: () => {
              preferencesStore.timestampFormat = "12-hour";
              preferencesStore.persist();
            },
          })
          SettingsChoiceRow({
            title: tr("24-hour", "24 小时制"),
            selected: preferencesStore.timestampFormat === "24-hour",
            showDivider: false,
            onSelect: () => {
              preferencesStore.timestampFormat = "24-hour";
              preferencesStore.persist();
            },
          })
        }

      SettingsSection({
        title: tr("Confirmations", "操作二次确认"),
      }) {
          SettingsToggleRow({
            title: tr("Confirm thread delete", "删除会话前确认"),
            value: preferencesStore.confirmThreadDelete,
            onChange: (v: boolean) => {
              preferencesStore.confirmThreadDelete = v;
              preferencesStore.persist();
            },
          })
          SettingsToggleRow({
            title: tr("Confirm thread archive", "归档会话前确认"),
            value: preferencesStore.confirmThreadArchive,
            onChange: (v: boolean) => {
              preferencesStore.confirmThreadArchive = v;
              preferencesStore.persist();
            },
          })
          SettingsToggleRow({
            title: tr("Confirm terminal close", "关闭终端前确认"),
            value: preferencesStore.confirmTerminalClose,
            showDivider: false,
            onChange: (v: boolean) => {
              preferencesStore.confirmTerminalClose = v;
              preferencesStore.persist();
            },
          })
        }
    }
    .width("100%")
  }
}

@ComponentV2
export struct ThreadRowsSettingsPage {
  build() {
    Column({ space: 16 }) {
      // Live preview card of how thread rows look
      SettingsSection({
        title: tr("Live row preview", "实时预览"),
      }) {
          Row({ space: 10 }) {
            if (preferencesStore.showRowMonogram) {
              Column() {
                Text("T")
                  .fontSize(12)
                  .fontWeight(FontWeight.Bold)
                  .fontColor(themeStore.p.primary)
              }
              .width(26)
              .height(26)
              .borderRadius(8)
              .backgroundColor(`${themeStore.p.primary}26`)
              .justifyContent(FlexAlign.Center)
              .alignItems(HorizontalAlign.Center)
            }

            Column({ space: preferencesStore.threadRowCompact ? 2 : 4 }) {
              Row({ space: 6 }) {
                Column()
                  .width(7)
                  .height(7)
                  .borderRadius(4)
                  .backgroundColor(themeStore.p.online)
                Text(tr("Port Settings Hub to HarmonyOS tablet", "适配鸿蒙平板端与设置中心"))
                  .fontSize(preferencesStore.threadRowCompact ? 13 : 15)
                  .fontWeight(FontWeight.Medium)
                  .fontColor(themeStore.p.foreground)
                  .maxLines(preferencesStore.threadRowUniformHeight ? 1 : 2)
                  .textOverflow({ overflow: TextOverflow.Ellipsis })
                  .layoutWeight(1)
                if (preferencesStore.showRowTime) {
                  Text(tr("2m", "2分钟前"))
                    .fontSize(11)
                    .fontColor(themeStore.p.muted)
                }
              }
              .width("100%")

              if (
                preferencesStore.showRowModel ||
                preferencesStore.showRowBranch ||
                preferencesStore.showRowPr
              ) {
                Row({ space: 6 }) {
                  if (preferencesStore.showRowModel) {
                    Text("Gemini 4-neon")
                      .fontSize(11)
                      .fontColor(themeStore.p.secondary)
                  }
                  if (preferencesStore.showRowBranch) {
                    Text("⎇ feat/settings")
                      .fontSize(11)
                      .fontColor(themeStore.p.muted)
                  }
                  if (preferencesStore.showRowPr) {
                    Text("PR #42")
                      .fontSize(10)
                      .fontWeight(FontWeight.Bold)
                      .fontColor(themeStore.p.online)
                      .padding({ left: 6, right: 6, top: 1, bottom: 1 })
                      .borderRadius(8)
                      .backgroundColor(`${themeStore.p.online}1F`)
                  }
                }
                .width("100%")
              }
            }
            .alignItems(HorizontalAlign.Start)
            .layoutWeight(1)
          }
          .width("100%")
          .padding(preferencesStore.threadRowCompact ? 10 : 14)
        }

      SettingsSection({
        title: tr("Row height & density", "行高与密度"),
      }) {
          SettingsToggleRow({
            title: tr("Uniform row height", "统一行高"),
            description: tr(
              "Keep all thread cards the same height by clamping titles to one line.",
              "将标题限制为单行，使每个会话卡片高度一致。",
            ),
            value: preferencesStore.threadRowUniformHeight,
            onChange: (v: boolean) => {
              preferencesStore.threadRowUniformHeight = v;
              preferencesStore.persist();
            },
          })
          SettingsToggleRow({
            title: tr("Compact density", "紧凑模式"),
            description: tr(
              "Fit more threads on screen with tighter vertical padding.",
              "收紧上下边距与字号，同屏展示更多会话。",
            ),
            value: preferencesStore.threadRowCompact,
            showDivider: false,
            onChange: (v: boolean) => {
              preferencesStore.threadRowCompact = v;
              preferencesStore.persist();
            },
          })
        }

      SettingsSection({
        title: tr("Visible details", "显示字段"),
      }) {
          SettingsToggleRow({
            title: tr("Project monogram", "项目首字母图标"),
            value: preferencesStore.showRowMonogram,
            onChange: (v: boolean) => {
              preferencesStore.showRowMonogram = v;
              preferencesStore.persist();
            },
          })
          SettingsToggleRow({
            title: tr("Git branch / worktree", "Git 分支 / 工作树"),
            value: preferencesStore.showRowBranch,
            onChange: (v: boolean) => {
              preferencesStore.showRowBranch = v;
              preferencesStore.persist();
            },
          })
          SettingsToggleRow({
            title: tr("Model / provider", "模型 / 提供商"),
            value: preferencesStore.showRowModel,
            onChange: (v: boolean) => {
              preferencesStore.showRowModel = v;
              preferencesStore.persist();
            },
          })
          SettingsToggleRow({
            title: tr("Pull request badge", "PR 状态徽章"),
            value: preferencesStore.showRowPr,
            onChange: (v: boolean) => {
              preferencesStore.showRowPr = v;
              preferencesStore.persist();
            },
          })
          SettingsToggleRow({
            title: tr("Relative timestamp", "相对时间"),
            value: preferencesStore.showRowTime,
            showDivider: false,
            onChange: (v: boolean) => {
              preferencesStore.showRowTime = v;
              preferencesStore.persist();
            },
          })
        }

      Button(tr("Reset thread rows to default", "恢复默认会话列表样式"))
        .fontSize(14)
        .fontWeight(FontWeight.Medium)
        .width("100%")
        .height(42)
        .borderRadius(14)
        .backgroundColor(themeStore.p.cardAlt)
        .fontColor(themeStore.p.foreground)
        .border({ width: 1, color: themeStore.p.border })
        .onClick(() => {
          preferencesStore.resetThreadRows();
        })
    }
    .width("100%")
  }
}

@ComponentV2
export struct NavigationTabsSettingsPage {
  @Computed
  get tabRows(): NavTabRowView[] {
    const _lang = activeLanguage();
    const order = preferencesStore.navigationTabOrder;
    const hiddenList = preferencesStore.hiddenNavigationTabs;
    const out: NavTabRowView[] = [];
    for (let i = 0; i < order.length; i++) {
      const tab = order[i];
      out.push({
        tab,
        index: i,
        hidden: hiddenList.includes(tab),
        label: navTabLabel(tab),
        icon: navTabIcon(tab),
        canMoveUp: i > 0,
        canMoveDown: i < order.length - 1,
        showDivider: i < order.length - 1,
      });
    }
    if (_lang.length < 0) {
      return out;
    }
    return out;
  }

  build() {
    Column({ space: 16 }) {
      SettingsNote({
        text: tr(
          "Reorder or hide tabs in the phone bottom bar and tablet header. Settings always stays last. Saved on this device.",
          "调整手机底栏与平板顶栏的标签顺序或隐藏项。「设置」始终固定在末尾，保存在本地设备。",
        ),
      })

      SettingsSection({
        title: tr("Tab order", "标签顺序"),
      }) {
          ForEach(
            this.tabRows,
            (row: NavTabRowView) => {
              Column({ space: 0 }) {
                Row({ space: 10 }) {
                  Text(row.icon)
                    .fontSize(16)
                    .width(26)
                    .textAlign(TextAlign.Center)
                  Column({ space: 2 }) {
                    Text(row.label)
                      .fontSize(15)
                      .fontWeight(FontWeight.Medium)
                      .fontColor(row.hidden ? themeStore.p.muted : themeStore.p.foreground)
                    Text(
                      row.hidden
                        ? tr("Hidden", "已隐藏")
                        : tr(`Visible · Position ${row.index + 1}`, `显示中 · 第 ${row.index + 1} 位`),
                    )
                      .fontSize(11)
                      .fontColor(themeStore.p.muted)
                  }
                  .alignItems(HorizontalAlign.Start)
                  .layoutWeight(1)

                  Button(row.hidden ? tr("Show", "显示") : tr("Hide", "隐藏"))
                    .fontSize(12)
                    .height(30)
                    .padding({ left: 10, right: 10, top: 0, bottom: 0 })
                    .borderRadius(10)
                    .backgroundColor(themeStore.p.cardAlt)
                    .fontColor(themeStore.p.foreground)
                    .onClick(() => {
                      preferencesStore.toggleTabHidden(row.tab);
                    })

                  Button("↑")
                    .fontSize(13)
                    .width(30)
                    .height(30)
                    .padding(0)
                    .borderRadius(15)
                    .backgroundColor(themeStore.p.cardAlt)
                    .fontColor(themeStore.p.foreground)
                    .enabled(row.canMoveUp)
                    .opacity(row.canMoveUp ? 1 : 0.35)
                    .onClick(() => {
                      preferencesStore.moveTab(row.tab, -1);
                    })

                  Button("↓")
                    .fontSize(13)
                    .width(30)
                    .height(30)
                    .padding(0)
                    .borderRadius(15)
                    .backgroundColor(themeStore.p.cardAlt)
                    .fontColor(themeStore.p.foreground)
                    .enabled(row.canMoveDown)
                    .opacity(row.canMoveDown ? 1 : 0.35)
                    .onClick(() => {
                      preferencesStore.moveTab(row.tab, 1);
                    })
                }
                .width("100%")
                .padding({ left: 14, right: 12, top: 10, bottom: 10 })

                if (row.showDivider) {
                  Divider().color(themeStore.p.borderSubtle).margin({ left: 48 })
                }
              }
            },
            (row: NavTabRowView) =>
              `${row.tab}-${row.index}-${row.hidden ? 1 : 0}-${row.label}`,
          )
        }

      Button(tr("Reset tabs", "重置导航栏"))
        .fontSize(14)
        .fontWeight(FontWeight.Medium)
        .width("100%")
        .height(42)
        .borderRadius(14)
        .backgroundColor(themeStore.p.cardAlt)
        .fontColor(themeStore.p.foreground)
        .border({ width: 1, color: themeStore.p.border })
        .onClick(() => {
          preferencesStore.resetNavigationTabs();
        })
    }
    .width("100%")
  }
}

@ComponentV2
export struct ChatSettingsPage {
  build() {
    Column({ space: 16 }) {
      SettingsSection({
        title: tr("While the agent is running", "智能体运行中发送消息"),
      }) {
          SettingsChoiceRow({
            title: tr("Steer", "实时引导 (Steer)"),
            description: tr(
              "Your message reaches the agent right away, steering what it is working on.",
              "消息立即送达当前运行的智能体，动态调整执行方向。",
            ),
            selected: preferencesStore.followUpBehavior === "steer",
            onSelect: () => {
              preferencesStore.followUpBehavior = "steer";
              preferencesStore.persist();
            },
          })
          SettingsChoiceRow({
            title: tr("Queue", "排队等待 (Queue)"),
            description: tr(
              "Your message waits in queue and runs after the current turn finishes.",
              "消息进入队列，等当前回合完成后自动执行。",
            ),
            selected: preferencesStore.followUpBehavior === "queue",
            showDivider: false,
            onSelect: () => {
              preferencesStore.followUpBehavior = "queue";
              preferencesStore.persist();
            },
          })
        }

      SettingsSection({
        title: tr("Composer & Reading Width", "输入栏与阅读宽度"),
      }) {
          SettingsChoiceRow({
            title: tr("Effort display · Label", "推理强度显示 · 文字标签"),
            description: tr(
              "Show level name (Low / Medium / High) on the composer pill.",
              "在输入栏模型胶囊中显示文字等级（低 / 中 / 高 / 超高）。",
            ),
            selected: preferencesStore.effortDisplay === "label",
            onSelect: () => {
              preferencesStore.effortDisplay = "label";
              preferencesStore.persist();
            },
          })
          SettingsChoiceRow({
            title: tr("Effort display · Bars", "推理强度显示 · 信号柱"),
            description: tr(
              "Show compact rising signal bars (▂▄▆) on the composer pill.",
              "在输入栏模型胶囊中以紧凑信号柱（▂▄▆）展示。",
            ),
            selected: preferencesStore.effortDisplay === "bars",
            onSelect: () => {
              preferencesStore.effortDisplay = "bars";
              preferencesStore.persist();
            },
          })
          SettingsChoiceRow({
            title: tr("Chat width · Comfortable (760vp)", "阅读宽度 · 舒适 (760vp)"),
            selected: preferencesStore.chatWidth === "comfortable",
            onSelect: () => {
              preferencesStore.chatWidth = "comfortable";
              preferencesStore.persist();
            },
          })
          SettingsChoiceRow({
            title: tr("Chat width · Wide (980vp)", "阅读宽度 · 宽屏 (980vp)"),
            selected: preferencesStore.chatWidth === "wide",
            onSelect: () => {
              preferencesStore.chatWidth = "wide";
              preferencesStore.persist();
            },
          })
          SettingsChoiceRow({
            title: tr("Chat width · Full width", "阅读宽度 · 铺满"),
            selected: preferencesStore.chatWidth === "full",
            onSelect: () => {
              preferencesStore.chatWidth = "full";
              preferencesStore.persist();
            },
          })
          SettingsToggleRow({
            title: tr("Show skills in / menu", "在 / 菜单中展示 Skills"),
            value: preferencesStore.showSkillsInSlashMenu,
            showDivider: false,
            onChange: (v: boolean) => {
              preferencesStore.showSkillsInSlashMenu = v;
              preferencesStore.persist();
            },
          })
        }

      SettingsSection({
        title: tr("Attachments & Feedback", "附件与反馈"),
      }) {
          SettingsToggleRow({
            title: tr("Resize image attachments", "自动压缩图片附件"),
            description: tr(
              "Scale attached images to at most 2000px on the longest edge so providers accept long threads.",
              "将附件图片长边缩放至不超过 2000px，避免长会话触发模型大小限制。",
            ),
            value: preferencesStore.resizeImageAttachments,
            onChange: (v: boolean) => {
              preferencesStore.resizeImageAttachments = v;
              preferencesStore.persist();
            },
          })
          SettingsToggleRow({
            title: tr("Streaming haptics", "流式输出触感反馈"),
            description: tr(
              "Subtle tactile feedback while replies stream in.",
              "回复流式生成时提供轻微触感反馈。",
            ),
            value: preferencesStore.streamingHapticsEnabled,
            showDivider: false,
            onChange: (v: boolean) => {
              preferencesStore.streamingHapticsEnabled = v;
              preferencesStore.persist();
              if (v) {
                hapticsManager.streamTick();
              }
            },
          })
        }
    }
    .width("100%")
  }
}

@ComponentV2
export struct KeyboardSettingsPage {
  build() {
    Column({ space: 16 }) {
      SettingsSection({
        title: tr("Return key (hardware keyboard)", "回车键行为（外接键盘）"),
        footer: tr(
          "Applies to the composer when using an external keyboard on tablet or 2-in-1.",
          "使用平板/二合一外接键盘或软键盘回车键时生效。",
        ),
      }) {
          SettingsChoiceRow({
            title: tr("Send message", "直接发送消息"),
            description: tr("Enter sends the message immediately.", "按回车键立即发送当前消息。"),
            selected: preferencesStore.composerEnterBehavior === "send",
            onSelect: () => {
              preferencesStore.composerEnterBehavior = "send";
              preferencesStore.persist();
            },
          })
          SettingsChoiceRow({
            title: tr("Insert new line", "插入换行"),
            description: tr(
              "Enter inserts a new line; tap the send button to dispatch.",
              "按回车键换行，点击发送按钮提交消息。",
            ),
            selected: preferencesStore.composerEnterBehavior === "newline",
            showDivider: false,
            onSelect: () => {
              preferencesStore.composerEnterBehavior = "newline";
              preferencesStore.persist();
            },
          })
        }

      SettingsSection({
        title: tr("Shortcuts reference", "快捷键速查"),
      }) {
          ForEach(
            KEYBOARD_SHORTCUTS,
            (sc: ShortcutEntry, idx: number) => {
              Column({ space: 0 }) {
                Row() {
                  Text(tr(sc.en, sc.zh))
                    .fontSize(14)
                    .fontColor(themeStore.p.foreground)
                    .layoutWeight(1)
                  Text(sc.keys)
                    .fontSize(12)
                    .fontFamily("monospace")
                    .fontColor(themeStore.p.muted)
                    .padding({ left: 8, right: 8, top: 3, bottom: 3 })
                    .borderRadius(8)
                    .backgroundColor(themeStore.p.cardAlt)
                }
                .width("100%")
                .padding({ left: 14, right: 14, top: 10, bottom: 10 })

                if (idx < KEYBOARD_SHORTCUTS.length - 1) {
                  Divider().color(themeStore.p.borderSubtle).margin({ left: 14 })
                }
              }
            },
            (sc: ShortcutEntry) => `${sc.en}-${activeLanguage()}`,
          )
        }
    }
    .width("100%")
  }
}

@ComponentV2
export struct VoiceSettingsPage {
  @Local customWordsDraft: string = "";

  aboutToAppear(): void {
    this.customWordsDraft = preferencesStore.speechCustomWords;
  }

  build() {
    Column({ space: 16 }) {
      // Explicit rows (not static ForEach) so selection updates immediately!
      SettingsSection({
        title: tr("Transcription language", "语音识别语言"),
      }) {
          SettingsChoiceRow({
            title: tr("Auto-detect", "自动识别"),
            selected: preferencesStore.speechLanguage === "auto",
            onSelect: () => {
              preferencesStore.speechLanguage = "auto";
              preferencesStore.persist();
            },
          })
          SettingsChoiceRow({
            title: "English",
            selected: preferencesStore.speechLanguage === "en",
            onSelect: () => {
              preferencesStore.speechLanguage = "en";
              preferencesStore.persist();
            },
          })
          SettingsChoiceRow({
            title: tr("Chinese (Mandarin)", "中文（普通话）"),
            selected: preferencesStore.speechLanguage === "zh",
            onSelect: () => {
              preferencesStore.speechLanguage = "zh";
              preferencesStore.persist();
            },
          })
          SettingsChoiceRow({
            title: "日本語",
            selected: preferencesStore.speechLanguage === "ja",
            onSelect: () => {
              preferencesStore.speechLanguage = "ja";
              preferencesStore.persist();
            },
          })
          SettingsChoiceRow({
            title: "한국어",
            selected: preferencesStore.speechLanguage === "ko",
            onSelect: () => {
              preferencesStore.speechLanguage = "ko";
              preferencesStore.persist();
            },
          })
          SettingsChoiceRow({
            title: "Español",
            selected: preferencesStore.speechLanguage === "es",
            showDivider: false,
            onSelect: () => {
              preferencesStore.speechLanguage = "es";
              preferencesStore.persist();
            },
          })
        }

      SettingsSection({
        title: tr("Dictation processing", "语音转写处理"),
      }) {
          SettingsToggleRow({
            title: tr("Streaming transcription", "实时流式转写"),
            description: tr(
              "Show words as you speak instead of waiting until recording stops.",
              "边说边出字，无需等待录音结束。",
            ),
            value: preferencesStore.speechStreaming,
            onChange: (v: boolean) => {
              preferencesStore.speechStreaming = v;
              preferencesStore.persist();
            },
          })
          SettingsToggleRow({
            title: tr("Silence filtering", "静音过滤"),
            description: tr(
              "Automatically trim leading and trailing silence before transcription.",
              "转写前自动裁剪首尾静音片段。",
            ),
            value: preferencesStore.speechSilenceFiltering,
            onChange: (v: boolean) => {
              preferencesStore.speechSilenceFiltering = v;
              preferencesStore.persist();
            },
          })
          SettingsToggleRow({
            title: tr("Remove filler words", "去除语气词"),
            description: tr(
              "Clean up spoken fillers (um, uh, like) from dictated prompts.",
              "自动清理口语中的「嗯、呃」等冗余语气词。",
            ),
            value: preferencesStore.speechRemoveFillerWords,
            onChange: (v: boolean) => {
              preferencesStore.speechRemoveFillerWords = v;
              preferencesStore.persist();
            },
          })
          SettingsToggleRow({
            title: tr("Translate speech to English", "自动翻译为英文"),
            value: preferencesStore.speechTranslateToEnglish,
            showDivider: false,
            onChange: (v: boolean) => {
              preferencesStore.speechTranslateToEnglish = v;
              preferencesStore.persist();
            },
          })
        }

      SettingsSection({
        title: tr("Read aloud", "语音朗读"),
      }) {
          SettingsChoiceRow({
            title: tr("Off", "关闭"),
            selected: preferencesStore.readAloudMode === "off",
            onSelect: () => {
              preferencesStore.readAloudMode = "off";
              preferencesStore.persist();
            },
          })
          SettingsChoiceRow({
            title: tr("Manual", "手动"),
            description: tr("Show a speak action on assistant messages.", "在助手消息上显示朗读按钮。"),
            selected: preferencesStore.readAloudMode === "manual",
            onSelect: () => {
              preferencesStore.readAloudMode = "manual";
              preferencesStore.persist();
            },
          })
          SettingsChoiceRow({
            title: tr("Auto", "自动"),
            description: tr("Read completed answers aloud automatically.", "回复完成后自动朗读。"),
            selected: preferencesStore.readAloudMode === "auto",
            showDivider: false,
            onSelect: () => {
              preferencesStore.readAloudMode = "auto";
              preferencesStore.persist();
            },
          })
        }

      SettingsSection({
        title: tr("Custom vocabulary", "自定义热词表"),
        footer: tr(
          "Comma-separated project names, symbols, or technical terms to bias transcription.",
          "用逗号分隔项目名、符号或专业术语，提高识别准确度。",
        ),
      }) {
          Column({ space: 8 }) {
            TextInput({
              placeholder: "ArkUI, hvigorw, t3code, Effect, DPoP",
              text: this.customWordsDraft,
            })
              .width("100%")
              .height(40)
              .fontSize(14)
              .borderRadius(12)
              .backgroundColor(themeStore.p.inputBackground)
              .fontColor(themeStore.p.foreground)
              .placeholderColor(themeStore.p.placeholder)
              .onChange((val: string) => {
                this.customWordsDraft = val;
              })
            Button(tr("Save vocabulary", "保存词表"))
              .fontSize(13)
              .height(34)
              .borderRadius(10)
              .backgroundColor(themeStore.p.cardAlt)
              .fontColor(themeStore.p.foreground)
              .onClick(() => {
                preferencesStore.speechCustomWords = this.customWordsDraft.trim();
                preferencesStore.persist();
              })
          }
          .width("100%")
          .padding(14)
          .alignItems(HorizontalAlign.End)
        }
    }
    .width("100%")
  }
}
