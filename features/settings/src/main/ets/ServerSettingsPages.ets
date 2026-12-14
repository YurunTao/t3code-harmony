/**
 * Server-Backed & System Settings Pages matching `apps/mobile-nitro/src/features/settings/`:
 *  - ProvidersSettingsPage
 *  - ThreadsServerSettingsPage
 *  - ScheduledTasksSettingsPage
 *  - McpToolsSettingsPage
 *  - ProjectsSettingsPage
 *  - SourceControlSettingsPage
 *  - WorktreesSettingsPage
 *  - MaintenanceSettingsPage
 *  - LabsSettingsPage
 *  - ArchiveSettingsPage
 *  - AboutSettingsPage (App Info + Client Storage + Diagnostics + Open Source Licenses + Legal)
 */

import {
  activeLanguage,
  localizeEnvPhase,
  preferencesStore,
  ServerSettingsStore,
  T3RuntimeClient,
  themeStore,
  tr,
  type ArchivedThreadView,
  type EnvironmentSummary,
  type McpServerView,
  type ProjectRow,
  type ScheduledTaskView,
  type ServerProviderStatusView,
  type ServerSettingsView,
} from "t3runtime";
import {
  SettingsChoiceRow,
  SettingsNote,
  SettingsSection,
  SettingsStepperRow,
  SettingsToggleRow,
} from "./SettingsControls.ets";

function makePatch(key: string, value: Object | null | boolean | number | string): Record<string, Object | null | boolean | number | string> {
  const obj: Record<string, Object | null | boolean | number | string> = {};
  obj[key] = value;
  return obj;
}

function formatByteSize(bytes: number): string {
  if (bytes < 1024) return `${bytes} B`;
  if (bytes < 1024 * 1024) return `${(bytes / 1024).toFixed(1)} KB`;
  return `${(bytes / (1024 * 1024)).toFixed(2)} MB`;
}

// ============================================================
// 1. Providers Settings Page
// ============================================================

@ComponentV2
export struct ProvidersSettingsPage {
  @Param serverStore: ServerSettingsStore = new ServerSettingsStore();
  @Local revealedEmails: Record<string, boolean> = {};

  private isEmailRevealed(id: string): boolean {
    return this.revealedEmails[id] === true;
  }

  private toggleEmailReveal(id: string): void {
    const next: Record<string, boolean> = {};
    const keys = Object.keys(this.revealedEmails);
    for (let i = 0; i < keys.length; i++) {
      next[keys[i]] = this.revealedEmails[keys[i]];
    }
    next[id] = !this.isEmailRevealed(id);
    this.revealedEmails = next;
  }

  private statusLabel(p: ServerProviderStatusView): string {
    if (!p.enabled) return tr("Turned off", "已关闭");
    if (!p.installed) return tr("Not installed", "未安装");
    if (p.authStatus === "authenticated") return tr("Signed in", "已登录");
    if (p.authStatus === "unauthenticated") return tr("Not signed in", "未登录");
    return p.authStatus.length > 0 ? p.authStatus : tr("Ready", "就绪");
  }

  build() {
    Column({ space: 16 }) {
      if (this.serverStore.environmentId.length === 0) {
        SettingsNote({
          text: tr(
            "Connect an environment first to inspect and manage its AI providers.",
            "请先连接开发主机，以查看和管理其模型提供商。",
          ),
        })
      } else if (this.serverStore.settings === null) {
        SettingsNote({
          text: this.serverStore.loading
            ? tr("Loading providers from server…", "正在从主机加载提供商配置…")
            : tr("No provider configuration loaded yet.", "暂未加载到提供商配置。"),
        })
      } else {
        Row({ space: 8 }) {
          Text(
            tr(
              `${this.serverStore.settings.providers.length} configured providers`,
              `已配置 ${this.serverStore.settings.providers.length} 个提供商`,
            ),
          )
            .fontSize(13)
            .fontColor(themeStore.p.muted)
            .layoutWeight(1)
          Button(this.serverStore.saving ? tr("Refreshing…", "刷新中…") : tr("Refresh", "刷新"))
            .fontSize(12)
            .height(30)
            .borderRadius(10)
            .backgroundColor(themeStore.p.cardAlt)
            .fontColor(themeStore.p.foreground)
            .enabled(!this.serverStore.saving)
            .onClick(() => {
              this.serverStore.refreshProviders();
            })
        }
        .width("100%")

        SettingsSection({
          title: tr("Provider accounts", "提供商账号")
        }) {
            if (this.serverStore.settings !== null && this.serverStore.settings.providers.length === 0) {
              Text(tr("No providers advertised by this server.", "当前主机未上报任何可用提供商。"))
                .fontSize(14)
                .fontColor(themeStore.p.muted)
                .padding(14)
                .width("100%")
            } else if (this.serverStore.settings !== null) {
              ForEach(
                this.serverStore.settings.providers.slice(),
                (p: ServerProviderStatusView, idx: number) => {
                  Column({ space: 0 }) {
                    Column({ space: 8 }) {
                      Row({ space: 10 }) {
                        Column()
                          .width(9)
                          .height(9)
                          .borderRadius(5)
                          .backgroundColor(
                            !p.enabled || !p.installed
                              ? themeStore.p.muted
                              : p.authStatus === "authenticated"
                                ? themeStore.p.online
                                : themeStore.p.warningForeground,
                          )
                        Column({ space: 2 }) {
                          Text(p.displayName)
                            .fontSize(15)
                            .fontWeight(FontWeight.Bold)
                            .fontColor(themeStore.p.foreground)
                          Text(
                            tr(
                              `${p.driver} · ${this.statusLabel(p)} · ${p.modelCount} models`,
                              `${p.driver} · ${this.statusLabel(p)} · ${p.modelCount} 个模型`,
                            ),
                          )
                            .fontSize(12)
                            .fontColor(themeStore.p.muted)
                        }
                        .alignItems(HorizontalAlign.Start)
                        .layoutWeight(1)
                      }
                      .width("100%")

                      if (p.authEmail.length > 0) {
                        Text(
                          this.isEmailRevealed(p.instanceId)
                            ? tr(`Account: ${p.authEmail} (tap to hide)`, `账号：${p.authEmail}（点击隐藏）`)
                            : tr("Account: ••••••@•••••• (tap to reveal)", "账号：••••••@••••••（点击查看）"),
                        )
                          .fontSize(12)
                          .fontColor(themeStore.p.secondary)
                          .onClick(() => {
                            this.toggleEmailReveal(p.instanceId);
                          })
                      }

                      if (p.defaultModel.length > 0) {
                        Text(tr(`Default model: ${p.defaultModel}`, `默认模型：${p.defaultModel}`))
                          .fontSize(11)
                          .fontFamily("monospace")
                          .fontColor(themeStore.p.muted)
                      }

                      Row({ space: 8 }) {
                        if (p.canAuthenticate && p.enabled && p.installed) {
                          Button(
                            p.authStatus === "authenticated"
                              ? tr("Change account", "切换账号")
                              : tr("Sign in", "登录"),
                          )
                            .fontSize(12)
                            .height(32)
                            .borderRadius(10)
                            .backgroundColor(themeStore.p.primary)
                            .fontColor(themeStore.p.primaryForeground)
                            .enabled(!this.serverStore.saving)
                            .onClick(() => {
                              this.serverStore.startProviderAuth(p.instanceId);
                            })
                        }
                        if (p.authStatus === "authenticated" && p.canLogout) {
                          Button(tr("Sign out", "退出登录"))
                            .fontSize(12)
                            .height(32)
                            .borderRadius(10)
                            .backgroundColor(themeStore.p.dangerBackground)
                            .fontColor(themeStore.p.danger)
                            .enabled(!this.serverStore.saving)
                            .onClick(() => {
                              this.serverStore.logoutProviderAuth(p.instanceId);
                            })
                        }
                        if (p.documentationUrl.length > 0) {
                          Button(tr("Docs", "文档"))
                            .fontSize(12)
                            .height(32)
                            .borderRadius(10)
                            .backgroundColor(themeStore.p.cardAlt)
                            .fontColor(themeStore.p.foreground)
                            .onClick(() => {
                              T3RuntimeClient.shared().openExternalUrl(p.documentationUrl).catch(() => undefined);
                            })
                        }
                      }
                    }
                    .width("100%")
                    .padding(14)
                    .alignItems(HorizontalAlign.Start)

                    if (this.serverStore.settings !== null && idx < this.serverStore.settings.providers.length - 1) {
                      Divider().color(themeStore.p.borderSubtle).margin({ left: 14 })
                    }
                  }
                },
                (p: ServerProviderStatusView) => `${p.instanceId}-${p.authStatus}-${p.enabled ? 1 : 0}-${this.isEmailRevealed(p.instanceId) ? 1 : 0}-${activeLanguage()}`,
              )
            }
          }
      }
    }
    .width("100%")
  }
}

// ============================================================
// 2. Server Threads Settings Page
// ============================================================

@ComponentV2
export struct ThreadsServerSettingsPage {
  @Param serverStore: ServerSettingsStore = new ServerSettingsStore();

  private s(): ServerSettingsView | null {
    return this.serverStore.settings;
  }

  build() {
    Column({ space: 16 }) {
      if (this.serverStore.environmentId.length === 0) {
        SettingsNote({
          text: tr(
            "Connect an environment to change its thread defaults and auto-settle rules.",
            "连接开发主机后即可修改默认会话策略与自动完结规则。",
          ),
        })
      } else if (this.s() === null) {
        SettingsNote({
          text: this.serverStore.loading
            ? tr("Loading server settings…", "正在加载服务端设置…")
            : tr("Server settings unavailable.", "暂无法获取服务端设置。"),
        })
      } else {
        if (this.s()!.managedOrganization.length > 0) {
          SettingsNote({
            text: tr(
              `Some settings are managed by ${this.s()!.managedOrganization}.`,
              `部分设置由组织 ${this.s()!.managedOrganization} 统一托管。`,
            ),
          })
        }

        SettingsSection({
          title: tr("Default workspace", "默认工作空间")
        }) {
            SettingsChoiceRow({
              title: tr("Inherit", "继承仓库配置"),
              description: tr("Use the repository's t3.json, or the current checkout.", "优先遵循仓库 t3.json 配置，否则使用当前目录。"),
              selected: this.s()!.defaultThreadEnvMode === "",
              disabled: this.serverStore.saving,
              onSelect: () => {
                this.serverStore.patch(makePatch("defaultThreadEnvMode", null));
              },
            })
            SettingsChoiceRow({
              title: tr("Current checkout", "当前工作目录"),
              description: tr("Start new threads in the existing workspace.", "直接在现有工作区目录中开启新会话。"),
              selected: this.s()!.defaultThreadEnvMode === "local",
              disabled: this.serverStore.saving,
              onSelect: () => {
                this.serverStore.patch(makePatch("defaultThreadEnvMode", "local"));
              },
            })
            SettingsChoiceRow({
              title: tr("New worktree", "独立 Git 工作树 (Worktree)"),
              description: tr("Give each new thread a separate Git worktree checkout.", "为每个新会话自动创建隔离的 Git Worktree 目录。"),
              selected: this.s()!.defaultThreadEnvMode === "worktree",
              disabled: this.serverStore.saving,
              showDivider: false,
              onSelect: () => {
                this.serverStore.patch(makePatch("defaultThreadEnvMode", "worktree"));
              },
            })
          }

        SettingsSection({
          title: tr("Default permissions", "默认执行权限")
        }) {
            SettingsChoiceRow({
              title: tr("Supervised", "人工审批"),
              description: tr("Ask before commands and file changes.", "执行命令和修改文件前均询问确认。"),
              selected: this.s()!.defaultRuntimeMode === "approval-required",
              disabled: this.serverStore.saving,
              onSelect: () => {
                this.serverStore.patch(makePatch("defaultRuntimeMode", "approval-required"));
              },
            })
            SettingsChoiceRow({
              title: tr("Auto-accept edits", "自动允许修改文件"),
              description: tr("Auto-approve edits, ask before other actions.", "自动批准文件编辑，其他操作仍询问确认。"),
              selected: this.s()!.defaultRuntimeMode === "auto-accept-edits",
              disabled: this.serverStore.saving,
              onSelect: () => {
                this.serverStore.patch(makePatch("defaultRuntimeMode", "auto-accept-edits"));
              },
            })
            SettingsChoiceRow({
              title: tr("Auto", "自动模式"),
              description: tr("Supported providers approve routine actions; others still ask.", "支持的提供商自动放行常规操作，其余操作询问确认。"),
              selected: this.s()!.defaultRuntimeMode === "auto",
              disabled: this.serverStore.saving,
              onSelect: () => {
                this.serverStore.patch(makePatch("defaultRuntimeMode", "auto"));
              },
            })
            SettingsChoiceRow({
              title: tr("Full access", "完全权限"),
              description: tr("Allow commands and edits without prompts.", "无需确认直接允许所有命令与文件修改。"),
              selected: this.s()!.defaultRuntimeMode === "full-access",
              disabled: this.serverStore.saving,
              showDivider: false,
              onSelect: () => {
                this.serverStore.patch(makePatch("defaultRuntimeMode", "full-access"));
              },
            })
          }

        SettingsSection({
          title: tr("Response streaming", "回复输出方式")
        }) {
            SettingsChoiceRow({
              title: tr("Finished paragraphs", "逐段流式展示"),
              description: tr("Show each paragraph or code block as it completes.", "每完成一个段落或代码块即刻显示。"),
              selected: this.s()!.responseStreamingMode === "paragraph",
              disabled: this.serverStore.saving,
              onSelect: () => {
                this.serverStore.patch(makePatch("responseStreamingMode", "paragraph"));
              },
            })
            SettingsChoiceRow({
              title: tr("After the turn", "回合结束后统一展示"),
              description: tr("Show the full answer once the agent finishes its turn.", "等智能体完整结束本轮回复后再一次性展示。"),
              selected: this.s()!.responseStreamingMode === "turn",
              disabled: this.serverStore.saving,
              showDivider: false,
              onSelect: () => {
                this.serverStore.patch(makePatch("responseStreamingMode", "turn"));
              },
            })
          }

        SettingsSection({
          title: tr("Preview browser & Suggestions", "内置浏览器与快捷建议")
        }) {
            SettingsToggleRow({
              title: tr("Agent browser access", "允许智能体控制预览浏览器"),
              description: tr("Allow agents to drive the in-app preview browser.", "允许智能体操作应用内置的网页预览浏览器。"),
              value: this.s()!.enableAgentBrowserAccess,
              disabled: this.serverStore.saving,
              onChange: (v: boolean) => {
                this.serverStore.patch(makePatch("enableAgentBrowserAccess", v));
              },
            })
            SettingsToggleRow({
              title: tr("Prompt suggestions", "后续提示词建议"),
              description: tr("Generate contextual follow-up prompt chips after turns.", "每轮对话结束后自动推荐下一步可追问的快捷提示。"),
              value: this.s()!.promptSuggestionsEnabled,
              disabled: this.serverStore.saving,
              showDivider: false,
              onChange: (v: boolean) => {
                this.serverStore.patch(makePatch("promptSuggestionsEnabled", v));
              },
            })
          }

        SettingsSection({
          title: tr("Usage limits", "额度限流处理")
        }) {
            SettingsToggleRow({
              title: tr("Resume after usage limits", "额度恢复后自动继续"),
              description: tr("Automatically resume threads when provider rate limits reset.", "当提供商限流/配额窗口重置后自动恢复中断的会话。"),
              value: this.s()!.autoResumeLimitedThreads,
              disabled: this.serverStore.saving,
              onChange: (v: boolean) => {
                this.serverStore.patch(makePatch("autoResumeLimitedThreads", v));
              },
            })
            SettingsToggleRow({
              title: tr("Snooze until limits reset", "限流期间自动暂挂"),
              description: tr("Snooze threads until their provider usage limits reset.", "触发限流时自动延后会话，直至配额恢复。"),
              value: this.s()!.snoozeLimitedThreads,
              disabled: this.serverStore.saving,
              showDivider: false,
              onChange: (v: boolean) => {
                this.serverStore.patch(makePatch("snoozeLimitedThreads", v));
              },
            })
          }

        SettingsSection({
          title: tr("Auto-settle", "自动完结规则")
        }) {
            SettingsToggleRow({
              title: tr("Auto-settle merged threads", "PR 合并后自动完结会话"),
              description: tr("Automatically settle threads when their pull request is merged.", "关联的 Pull Request 合并后自动将会话标记为已完结。"),
              value: this.s()!.sidebarAutoSettleOnMerge,
              disabled: this.serverStore.saving,
              onChange: (v: boolean) => {
                this.serverStore.patch(makePatch("sidebarAutoSettleOnMerge", v));
              },
            })
            SettingsToggleRow({
              title: tr("Keep threads with open PRs", "保留存在未合并 PR 的会话"),
              value: this.s()!.sidebarAutoSettleKeepPullRequests,
              disabled: this.serverStore.saving,
              onChange: (v: boolean) => {
                this.serverStore.patch(makePatch("sidebarAutoSettleKeepPullRequests", v));
              },
            })
            SettingsToggleRow({
              title: tr("Auto-settle inactive threads", "自动完结长期不活跃会话"),
              value: this.s()!.sidebarAutoSettleAfterDays !== null,
              disabled: this.serverStore.saving,
              showDivider: this.s()!.sidebarAutoSettleAfterDays !== null,
              onChange: (v: boolean) => {
                this.serverStore.patch(makePatch("sidebarAutoSettleAfterDays", v ? 7 : null));
              },
            })
            if (this.s()!.sidebarAutoSettleAfterDays !== null) {
              SettingsStepperRow({
                title: tr("Inactive days", "不活跃天数阈值"),
                valueLabel: tr(`${this.s()!.sidebarAutoSettleAfterDays} d`, `${this.s()!.sidebarAutoSettleAfterDays} 天`),
                canDecrease: (this.s()!.sidebarAutoSettleAfterDays ?? 7) > 1,
                canIncrease: (this.s()!.sidebarAutoSettleAfterDays ?? 7) < 90,
                disabled: this.serverStore.saving,
                showDivider: false,
                onDecrease: () => {
                  const cur = this.s()!.sidebarAutoSettleAfterDays ?? 7;
                  this.serverStore.patch(makePatch("sidebarAutoSettleAfterDays", Math.max(1, cur - 1)));
                },
                onIncrease: () => {
                  const cur = this.s()!.sidebarAutoSettleAfterDays ?? 7;
                  this.serverStore.patch(makePatch("sidebarAutoSettleAfterDays", Math.min(90, cur + 1)));
                },
              })
            }
          }
      }
    }
    .width("100%")
  }
}

// ============================================================
// 3. Scheduled Tasks Page
// ============================================================

@ComponentV2
export struct ScheduledTasksSettingsPage {
  @Param serverStore: ServerSettingsStore = new ServerSettingsStore();
  @Param projects: ProjectRow[] = [];

  @Local showCreateForm: boolean = false;
  @Local titleDraft: string = "";
  @Local promptDraft: string = "";
  @Local selectedProjectId: string = "";
  @Local scheduleKind: "interval" | "daily" = "daily";
  @Local dailyTime: string = "09:00";
  @Local intervalMinutes: number = 60;

  private resolvedProjectId(): string {
    if (this.selectedProjectId.length > 0) return this.selectedProjectId;
    return this.projects.length > 0 ? this.projects[0].id : "";
  }

  build() {
    Column({ space: 16 }) {
      if (this.serverStore.environmentId.length === 0) {
        SettingsNote({
          text: tr(
            "Connect an environment to view and create scheduled agent tasks.",
            "连接开发主机后即可查看与创建定时智能体任务。",
          ),
        })
      } else {
        Row({ space: 8 }) {
          Text(
            tr(
              `${this.serverStore.scheduledTasks.length} scheduled tasks`,
              `共 ${this.serverStore.scheduledTasks.length} 个定时任务`,
            ),
          )
            .fontSize(13)
            .fontColor(themeStore.p.muted)
            .layoutWeight(1)
          Button(this.showCreateForm ? tr("Cancel", "取消") : tr("+ New Task", "+ 新建任务"))
            .fontSize(12)
            .fontWeight(FontWeight.Medium)
            .height(32)
            .borderRadius(10)
            .backgroundColor(this.showCreateForm ? themeStore.p.cardAlt : themeStore.p.primary)
            .fontColor(this.showCreateForm ? themeStore.p.foreground : themeStore.p.primaryForeground)
            .onClick(() => {
              this.showCreateForm = !this.showCreateForm;
            })
        }
        .width("100%")

        if (this.showCreateForm) {
          SettingsSection({
            title: tr("New scheduled task", "新建定时任务")
          }) {
              Column({ space: 10 }) {
                TextInput({
                  placeholder: tr("Task title (e.g. Daily test sweep)", "任务名称（如：每日测试巡检）"),
                  text: this.titleDraft,
                })
                  .width("100%")
                  .height(40)
                  .fontSize(14)
                  .borderRadius(12)
                  .backgroundColor(themeStore.p.inputBackground)
                  .fontColor(themeStore.p.foreground)
                  .placeholderColor(themeStore.p.placeholder)
                  .onChange((v: string) => {
                    this.titleDraft = v;
                  })

                TextArea({
                  placeholder: tr("Prompt sent to the agent when this task runs…", "定时触发时发送给智能体的指令…"),
                  text: this.promptDraft,
                })
                  .width("100%")
                  .height(84)
                  .fontSize(14)
                  .borderRadius(12)
                  .backgroundColor(themeStore.p.inputBackground)
                  .fontColor(themeStore.p.foreground)
                  .placeholderColor(themeStore.p.placeholder)
                  .onChange((v: string) => {
                    this.promptDraft = v;
                  })

                if (this.projects.length > 0) {
                  Scroll() {
                    Row({ space: 6 }) {
                      ForEach(this.projects, (proj: ProjectRow) => {
                        Button(proj.title)
                          .fontSize(12)
                          .height(30)
                          .borderRadius(10)
                          .backgroundColor(
                            this.resolvedProjectId() === proj.id ? themeStore.p.primary : themeStore.p.cardAlt,
                          )
                          .fontColor(
                            this.resolvedProjectId() === proj.id
                              ? themeStore.p.primaryForeground
                              : themeStore.p.foreground,
                          )
                          .onClick(() => {
                            this.selectedProjectId = proj.id;
                          })
                      }, (proj: ProjectRow) => `${proj.id}-${this.resolvedProjectId() === proj.id ? 1 : 0}`)
                    }
                  }
                  .scrollable(ScrollDirection.Horizontal)
                  .scrollBar(BarState.Off)
                  .width("100%")
                }

                Row({ space: 8 }) {
                  Button(tr("Daily", "每天定时"))
                    .fontSize(12)
                    .height(32)
                    .borderRadius(10)
                    .layoutWeight(1)
                    .backgroundColor(this.scheduleKind === "daily" ? themeStore.p.primary : themeStore.p.cardAlt)
                    .fontColor(
                      this.scheduleKind === "daily" ? themeStore.p.primaryForeground : themeStore.p.foreground,
                    )
                    .onClick(() => {
                      this.scheduleKind = "daily";
                    })
                  Button(tr("Every N min", "按分钟间隔"))
                    .fontSize(12)
                    .height(32)
                    .borderRadius(10)
                    .layoutWeight(1)
                    .backgroundColor(this.scheduleKind === "interval" ? themeStore.p.primary : themeStore.p.cardAlt)
                    .fontColor(
                      this.scheduleKind === "interval" ? themeStore.p.primaryForeground : themeStore.p.foreground,
                    )
                    .onClick(() => {
                      this.scheduleKind = "interval";
                    })
                }
                .width("100%")

                if (this.scheduleKind === "daily") {
                  TextInput({ placeholder: "09:00 (HH:MM)", text: this.dailyTime })
                    .width("100%")
                    .height(38)
                    .fontSize(14)
                    .borderRadius(10)
                    .backgroundColor(themeStore.p.inputBackground)
                    .fontColor(themeStore.p.foreground)
                    .onChange((v: string) => {
                      this.dailyTime = v;
                    })
                } else {
                  SettingsStepperRow({
                    title: tr("Interval", "执行间隔"),
                    valueLabel: tr(`${this.intervalMinutes}m`, `${this.intervalMinutes} 分钟`),
                    canDecrease: this.intervalMinutes > 15,
                    canIncrease: this.intervalMinutes < 720,
                    showDivider: false,
                    onDecrease: () => {
                      this.intervalMinutes = Math.max(15, this.intervalMinutes - 15);
                    },
                    onIncrease: () => {
                      this.intervalMinutes = Math.min(720, this.intervalMinutes + 15);
                    },
                  })
                }

                Button(tr("Create Scheduled Task", "创建定时任务"))
                  .fontSize(14)
                  .fontWeight(FontWeight.Bold)
                  .width("100%")
                  .height(40)
                  .borderRadius(12)
                  .backgroundColor(themeStore.p.primary)
                  .fontColor(themeStore.p.primaryForeground)
                  .enabled(
                    this.titleDraft.trim().length > 0 &&
                    this.promptDraft.trim().length > 0 &&
                    this.resolvedProjectId().length > 0,
                  )
                  .onClick(() => {
                    this.serverStore.createTask({
                      title: this.titleDraft.trim(),
                      prompt: this.promptDraft.trim(),
                      projectId: this.resolvedProjectId(),
                      dailyTime: this.scheduleKind === "daily" ? this.dailyTime.trim() : undefined,
                      intervalMinutes: this.scheduleKind === "interval" ? this.intervalMinutes : undefined,
                    });
                    this.titleDraft = "";
                    this.promptDraft = "";
                    this.showCreateForm = false;
                  })
              }
              .width("100%")
              .padding(14)
            }
        }

        SettingsSection({
          title: tr("Automations", "自动化列表")
        }) {
            if (this.serverStore.scheduledTasks.length === 0) {
              Text(tr("No scheduled tasks configured on this computer yet.", "当前主机暂未配置定时任务。"))
                .fontSize(14)
                .fontColor(themeStore.p.muted)
                .padding(14)
                .width("100%")
            } else {
              ForEach(
                this.serverStore.scheduledTasks,
                (task: ScheduledTaskView, idx: number) => {
                  Column({ space: 0 }) {
                    Column({ space: 6 }) {
                      Row({ space: 8 }) {
                        Text(task.title)
                          .fontSize(15)
                          .fontWeight(FontWeight.Bold)
                          .fontColor(themeStore.p.foreground)
                          .layoutWeight(1)
                        Text(task.enabled ? tr("Active", "启用中") : tr("Paused", "已暂停"))
                          .fontSize(11)
                          .fontWeight(FontWeight.Bold)
                          .fontColor(task.enabled ? themeStore.p.online : themeStore.p.muted)
                      }
                      .width("100%")

                      Text(`${task.scheduleSummary} · ${task.threadMode}`)
                        .fontSize(12)
                        .fontColor(themeStore.p.secondary)

                      if (task.lastRunError.length > 0) {
                        Text(tr(`Last run error: ${task.lastRunError}`, `上次运行报错：${task.lastRunError}`))
                          .fontSize(12)
                          .fontColor(themeStore.p.danger)
                      }

                      Row({ space: 8 }) {
                        Button(tr("Run now", "立即执行"))
                          .fontSize(12)
                          .height(30)
                          .borderRadius(10)
                          .backgroundColor(themeStore.p.primary)
                          .fontColor(themeStore.p.primaryForeground)
                          .onClick(() => {
                            this.serverStore.runTaskNow(task.id);
                          })
                        Button(task.enabled ? tr("Pause", "暂停") : tr("Resume", "恢复"))
                          .fontSize(12)
                          .height(30)
                          .borderRadius(10)
                          .backgroundColor(themeStore.p.cardAlt)
                          .fontColor(themeStore.p.foreground)
                          .onClick(() => {
                            this.serverStore.setTaskEnabled(task.id, !task.enabled);
                          })
                        Button(tr("Delete", "删除"))
                          .fontSize(12)
                          .height(30)
                          .borderRadius(10)
                          .backgroundColor(themeStore.p.dangerBackground)
                          .fontColor(themeStore.p.danger)
                          .onClick(() => {
                            this.serverStore.deleteTask(task.id);
                          })
                      }
                    }
                    .width("100%")
                    .padding(14)
                    .alignItems(HorizontalAlign.Start)

                    if (idx < this.serverStore.scheduledTasks.length - 1) {
                      Divider().color(themeStore.p.borderSubtle).margin({ left: 14 })
                    }
                  }
                },
                (task: ScheduledTaskView) => `${task.id}-${task.enabled ? 1 : 0}-${task.lastRunError}-${activeLanguage()}`,
              )
            }
          }
      }
    }
    .width("100%")
  }
}

// ============================================================
// 4. MCP Servers & Tools Page
// ============================================================

@ComponentV2
export struct McpToolsSettingsPage {
  @Param serverStore: ServerSettingsStore = new ServerSettingsStore();

  build() {
    Column({ space: 16 }) {
      if (this.serverStore.environmentId.length === 0 || this.serverStore.settings === null) {
        SettingsNote({
          text: tr(
            "Connect an environment to view and toggle its MCP servers and skills.",
            "连接开发主机后即可查看与开关 MCP 服务和 Skills 技能。",
          ),
        })
      } else {
        SettingsSection({
          title: tr("MCP Gateway", "MCP 网关"),
          footer: tr(
            "Expose T3's managed MCP server gateway to agent sessions on this environment.",
            "向当前主机的智能体会话开放 T3 托管的 MCP 服务网关。",
          ),
        }) {
            SettingsToggleRow({
              title: tr("Enable MCP Gateway", "启用 MCP 网关"),
              value: this.serverStore.settings!.mcpGatewayEnabled,
              disabled: this.serverStore.saving,
              showDivider: false,
              onChange: (v: boolean) => {
                this.serverStore.patch(makePatch("mcpGatewayEnabled", v));
              },
            })
          }

        SettingsSection({
          title: tr(
            `Configured MCP Servers (${this.serverStore.settings.mcpServers.length})`,
            `已配置的 MCP 服务 (${this.serverStore.settings.mcpServers.length})`,
          ),
        }) {
            if (this.serverStore.settings!.mcpServers.length === 0) {
              Text(tr("No custom MCP servers registered in T3 settings on this computer.", "该主机暂未在 T3 设置中注册自定义 MCP 服务。"))
                .fontSize(14)
                .fontColor(themeStore.p.muted)
                .padding(14)
                .width("100%")
            } else {
              ForEach(
                this.serverStore.settings!.mcpServers.slice(),
                (srv: McpServerView, idx: number) => {
                  SettingsToggleRow({
                    title: `${srv.name} (${srv.transport})`,
                    description: srv.target.length > 0 ? srv.target : tr("Configured on host", "已在主机上配置"),
                    value: !srv.disabledForAgents && srv.enabled,
                    disabled: this.serverStore.saving,
                    showDivider: idx < this.serverStore.settings!.mcpServers.length - 1,
                    onChange: (on: boolean) => {
                      this.serverStore.toggleAgentMcpServer(srv.name, !on);
                    },
                  })
                },
                (srv: McpServerView) => `${srv.name}-${srv.disabledForAgents ? 0 : 1}-${activeLanguage()}`,
              )
            }
          }

        if (this.serverStore.settings.disabledSkills.length > 0) {
          SettingsSection({
            title: tr(
              `Disabled Skills (${this.serverStore.settings.disabledSkills.length})`,
              `已禁用的 Skills (${this.serverStore.settings.disabledSkills.length})`,
            ),
          }) {
              Text(this.serverStore.settings!.disabledSkills.join(", "))
                .fontSize(13)
                .fontFamily("monospace")
                .fontColor(themeStore.p.muted)
                .padding(14)
                .width("100%")
            }
        }
      }
    }
    .width("100%")
  }
}

// ============================================================
// 5. Projects Settings Page
// ============================================================

@ComponentV2
export struct ProjectsSettingsPage {
  @Param serverStore: ServerSettingsStore = new ServerSettingsStore();
  @Param projects: ProjectRow[] = [];

  @Local showAddForm: boolean = false;
  @Local newTitle: string = "";
  @Local newPath: string = "";
  @Local editingProjectId: string = "";
  @Local renameDraft: string = "";
  @Local confirmingDeleteId: string = "";

  build() {
    Column({ space: 16 }) {
      if (this.serverStore.environmentId.length === 0) {
        SettingsNote({
          text: tr("Connect an environment to manage its projects and checkouts.", "连接开发主机后即可管理其项目与代码目录。"),
        })
      } else {
        Row({ space: 8 }) {
          Text(
            tr(
              `${this.projects.length} projects on connected computer`,
              `当前主机共有 ${this.projects.length} 个项目`,
            ),
          )
            .fontSize(13)
            .fontColor(themeStore.p.muted)
            .layoutWeight(1)
          Button(this.showAddForm ? tr("Cancel", "取消") : tr("+ Add Project", "+ 添加项目"))
            .fontSize(12)
            .fontWeight(FontWeight.Medium)
            .height(32)
            .borderRadius(10)
            .backgroundColor(this.showAddForm ? themeStore.p.cardAlt : themeStore.p.primary)
            .fontColor(this.showAddForm ? themeStore.p.foreground : themeStore.p.primaryForeground)
            .onClick(() => {
              this.showAddForm = !this.showAddForm;
            })
        }
        .width("100%")

        if (this.showAddForm) {
          SettingsSection({
            title: tr("Add project folder", "添加项目目录")
          }) {
              Column({ space: 10 }) {
                TextInput({ placeholder: tr("Project display name", "项目显示名称"), text: this.newTitle })
                  .width("100%")
                  .height(40)
                  .fontSize(14)
                  .borderRadius(12)
                  .backgroundColor(themeStore.p.inputBackground)
                  .fontColor(themeStore.p.foreground)
                  .onChange((v: string) => {
                    this.newTitle = v;
                  })
                TextInput({
                  placeholder: tr(
                    "Absolute folder path on host (e.g. D:\\code\\my-app)",
                    "主机上的绝对路径（如 D:\\code\\my-app）",
                  ),
                  text: this.newPath,
                })
                  .width("100%")
                  .height(40)
                  .fontSize(14)
                  .borderRadius(12)
                  .backgroundColor(themeStore.p.inputBackground)
                  .fontColor(themeStore.p.foreground)
                  .onChange((v: string) => {
                    this.newPath = v;
                  })
                Button(tr("Add Project", "添加项目"))
                  .fontSize(14)
                  .fontWeight(FontWeight.Bold)
                  .width("100%")
                  .height(40)
                  .borderRadius(12)
                  .backgroundColor(themeStore.p.primary)
                  .fontColor(themeStore.p.primaryForeground)
                  .enabled(this.newTitle.trim().length > 0 && this.newPath.trim().length > 0)
                  .onClick(() => {
                    this.serverStore.createProject(this.newTitle, this.newPath);
                    this.newTitle = "";
                    this.newPath = "";
                    this.showAddForm = false;
                  })
              }
              .width("100%")
              .padding(14)
            }
        }

        SettingsSection({
          title: tr("Projects", "项目列表")
        }) {
            if (this.projects.length === 0) {
              Text(tr("No projects found on this environment.", "当前环境暂无项目。"))
                .fontSize(14)
                .fontColor(themeStore.p.muted)
                .padding(14)
                .width("100%")
            } else {
              ForEach(this.projects, (proj: ProjectRow, idx: number) => {
                Column({ space: 0 }) {
                  Column({ space: 8 }) {
                    Row({ space: 10 }) {
                      Column() {
                        Text(proj.monogramInitial)
                          .fontSize(12)
                          .fontWeight(FontWeight.Bold)
                          .fontColor(proj.monogramFg)
                      }
                      .width(28)
                      .height(28)
                      .borderRadius(8)
                      .backgroundColor(proj.monogramBg)
                      .justifyContent(FlexAlign.Center)
                      .alignItems(HorizontalAlign.Center)

                      Column({ space: 2 }) {
                        Text(proj.title)
                          .fontSize(15)
                          .fontWeight(FontWeight.Bold)
                          .fontColor(themeStore.p.foreground)
                        if (proj.workspaceRoot.length > 0) {
                          Text(proj.workspaceRoot)
                            .fontSize(11)
                            .fontFamily("monospace")
                            .fontColor(themeStore.p.muted)
                            .maxLines(1)
                            .textOverflow({ overflow: TextOverflow.Ellipsis })
                        }
                      }
                      .alignItems(HorizontalAlign.Start)
                      .layoutWeight(1)
                    }
                    .width("100%")

                    if (this.editingProjectId === proj.id) {
                      Row({ space: 8 }) {
                        TextInput({ placeholder: tr("New title", "输入新名称"), text: this.renameDraft })
                          .layoutWeight(1)
                          .height(36)
                          .fontSize(13)
                          .borderRadius(10)
                          .backgroundColor(themeStore.p.inputBackground)
                          .fontColor(themeStore.p.foreground)
                          .onChange((v: string) => {
                            this.renameDraft = v;
                          })
                        Button(tr("Save", "保存"))
                          .fontSize(12)
                          .height(36)
                          .borderRadius(10)
                          .backgroundColor(themeStore.p.primary)
                          .fontColor(themeStore.p.primaryForeground)
                          .onClick(() => {
                            if (this.renameDraft.trim().length > 0) {
                              this.serverStore.updateProject(proj.id, { title: this.renameDraft.trim() });
                            }
                            this.editingProjectId = "";
                          })
                      }
                      .width("100%")
                    }

                    Row({ space: 6 }) {
                      Button(tr("Rename", "重命名"))
                        .fontSize(12)
                        .height(30)
                        .borderRadius(10)
                        .backgroundColor(themeStore.p.cardAlt)
                        .fontColor(themeStore.p.foreground)
                        .onClick(() => {
                          this.editingProjectId = this.editingProjectId === proj.id ? "" : proj.id;
                          this.renameDraft = proj.title;
                        })
                      Button(tr("Pin", "置顶"))
                        .fontSize(12)
                        .height(30)
                        .borderRadius(10)
                        .backgroundColor(themeStore.p.cardAlt)
                        .fontColor(themeStore.p.foreground)
                        .onClick(() => {
                          this.serverStore.updateProject(proj.id, { pinned: true });
                        })
                      Button(
                        this.confirmingDeleteId === proj.id
                          ? tr("Tap again to remove", "再次点击确认移除")
                          : tr("Remove", "移除"),
                      )
                        .fontSize(12)
                        .height(30)
                        .borderRadius(10)
                        .backgroundColor(themeStore.p.dangerBackground)
                        .fontColor(themeStore.p.danger)
                        .onClick(() => {
                          if (this.confirmingDeleteId === proj.id) {
                            this.confirmingDeleteId = "";
                            this.serverStore.deleteProject(proj.id);
                          } else {
                            this.confirmingDeleteId = proj.id;
                          }
                        })
                    }
                  }
                  .width("100%")
                  .padding(14)
                  .alignItems(HorizontalAlign.Start)

                  if (idx < this.projects.length - 1) {
                    Divider().color(themeStore.p.borderSubtle).margin({ left: 14 })
                  }
                }
              }, (proj: ProjectRow) => `${proj.id}-${this.editingProjectId === proj.id ? 1 : 0}-${this.confirmingDeleteId === proj.id ? 1 : 0}-${activeLanguage()}`)
            }
          }
      }
    }
    .width("100%")
  }
}

// ============================================================
// 6. Source Control & Issues Settings Page
// ============================================================

@ComponentV2
export struct SourceControlSettingsPage {
  @Param serverStore: ServerSettingsStore = new ServerSettingsStore();

  build() {
    Column({ space: 16 }) {
      if (this.serverStore.environmentId.length === 0 || this.serverStore.settings === null) {
        SettingsNote({
          text: tr(
            "Connect an environment to configure Git, Pull Requests, and clone settings.",
            "连接开发主机后即可配置 Git、拉取请求与克隆规则。",
          ),
        })
      } else {
        SettingsSection({
          title: tr("Pull requests", "拉取请求 (PR)")
        }) {
            SettingsToggleRow({
              title: tr("Remove agent credits when merging", "合并时移除智能体署名"),
              description: tr(
                "Strip agent co-author credits from merge and squash commits on hosts that support it.",
                "在支持的代码托管平台上，合并或压缩提交时自动去除智能体 Co-Author 署名。",
              ),
              value: this.serverStore.settings!.removeAgentCreditsOnMerge,
              disabled: this.serverStore.saving,
              onChange: (v: boolean) => {
                this.serverStore.patch(makePatch("removeAgentCreditsOnMerge", v));
              },
            })
            SettingsToggleRow({
              title: tr("Review guides", "AI 代码审查导读"),
              description: tr(
                "Generate structured AI review summaries for pull requests.",
                "为 Pull Request 自动生成结构化 AI 审查摘要。",
              ),
              value: this.serverStore.settings!.reviewGuidesEnabled,
              disabled: this.serverStore.saving,
              showDivider: false,
              onChange: (v: boolean) => {
                this.serverStore.patch(makePatch("reviewGuidesEnabled", v));
              },
            })
          }

        SettingsSection({
          title: tr("Default merge method", "默认合并方式")
        }) {
            SettingsChoiceRow({
              title: tr("Repository default", "跟随仓库默认"),
              selected: this.serverStore.settings!.pullRequestMergeMethod === "",
              disabled: this.serverStore.saving,
              onSelect: () => {
                this.serverStore.patch(makePatch("pullRequestMergeMethod", null));
              },
            })
            SettingsChoiceRow({
              title: tr("Squash and merge", "压缩并合并 (Squash)"),
              selected: this.serverStore.settings!.pullRequestMergeMethod === "squash",
              disabled: this.serverStore.saving,
              onSelect: () => {
                this.serverStore.patch(makePatch("pullRequestMergeMethod", "squash"));
              },
            })
            SettingsChoiceRow({
              title: tr("Create merge commit", "创建合并提交 (Merge)"),
              selected: this.serverStore.settings!.pullRequestMergeMethod === "merge",
              disabled: this.serverStore.saving,
              onSelect: () => {
                this.serverStore.patch(makePatch("pullRequestMergeMethod", "merge"));
              },
            })
            SettingsChoiceRow({
              title: tr("Rebase and merge", "变基并合并 (Rebase)"),
              selected: this.serverStore.settings!.pullRequestMergeMethod === "rebase",
              disabled: this.serverStore.saving,
              showDivider: false,
              onSelect: () => {
                this.serverStore.patch(makePatch("pullRequestMergeMethod", "rebase"));
              },
            })
          }

        SettingsSection({
          title: tr("Default branch & Clones", "默认分支与克隆布局")
        }) {
            SettingsToggleRow({
              title: tr("Automatically pull default branch", "自动拉取默认分支"),
              description: tr(
                "Keep the default branch up to date when there are no local changes.",
                "本地无未提交改动时自动同步默认分支最新代码。",
              ),
              value: this.serverStore.settings!.defaultAutoPull,
              disabled: this.serverStore.saving,
              onChange: (v: boolean) => {
                this.serverStore.patch(makePatch("defaultAutoPull", v));
              },
            })
            SettingsToggleRow({
              title: tr("Clone into host folders (ghq layout)", "按主机目录克隆 (ghq 布局)"),
              description: tr(
                "Place clones under host/owner/repo inside the base folder.",
                "在根目录下按 host/owner/repo 层级存放克隆的仓库。",
              ),
              value: this.serverStore.settings!.ghqCloneLayout,
              disabled: this.serverStore.saving,
              showDivider: false,
              onChange: (v: boolean) => {
                this.serverStore.patch(makePatch("ghqCloneLayout", v));
              },
            })
          }
      }
    }
    .width("100%")
  }
}

// ============================================================
// 7. Worktrees Settings Page
// ============================================================

@ComponentV2
export struct WorktreesSettingsPage {
  @Param serverStore: ServerSettingsStore = new ServerSettingsStore();
  @Local prefixDraft: string = "";
  @Local instructionsDraft: string = "";
  @Local worktreesDirDraft: string = "";
  @Local syncedEnvId: string = "";

  aboutToAppear(): void {
    this.syncDrafts();
  }

  private syncDrafts(): void {
    const s = this.serverStore.settings;
    if (s !== null && this.syncedEnvId !== this.serverStore.environmentId) {
      this.syncedEnvId = this.serverStore.environmentId;
      this.prefixDraft = s.branchNamePrefix;
      this.instructionsDraft = s.branchNameInstructions;
      this.worktreesDirDraft = s.worktreesDirectory;
    }
  }

  build() {
    Column({ space: 16 }) {
      if (this.serverStore.environmentId.length === 0 || this.serverStore.settings === null) {
        SettingsNote({
          text: tr(
            "Connect an environment to configure Git worktrees and branch naming.",
            "连接开发主机后即可配置 Git 工作树与分支命名规则。",
          ),
        })
      } else {
        SettingsSection({
          title: tr("New worktrees", "新建工作树")
        }) {
            SettingsToggleRow({
              title: tr("Start from remote", "基于远端最新提交创建"),
              description: tr(
                "Use the latest commit of the base branch's tracked remote branch; falls back to local branch if missing.",
                "基于基分支追踪的远端最新提交创建工作树；若无远端则回退到本地分支。",
              ),
              value: this.serverStore.settings!.newWorktreesStartFromOrigin,
              disabled: this.serverStore.saving,
              showDivider: false,
              onChange: (v: boolean) => {
                this.serverStore.patch(makePatch("newWorktreesStartFromOrigin", v));
              },
            })
          }

        SettingsSection({
          title: tr("Worktree submodules", "工作树子模块 (Submodules)")
        }) {
            SettingsChoiceRow({
              title: tr("Inherit", "继承仓库配置"),
              description: tr("Use repository t3.json, or initialize recursively.", "遵循仓库 t3.json，或默认递归初始化。"),
              selected: this.serverStore.settings!.worktreeSubmodules === "",
              disabled: this.serverStore.saving,
              onSelect: () => {
                this.serverStore.patch(makePatch("worktreeSubmodules", null));
              },
            })
            SettingsChoiceRow({
              title: tr("Recursive", "递归初始化"),
              description: tr("Initialize nested submodules too.", "同时递归初始化嵌套的子模块。"),
              selected: this.serverStore.settings!.worktreeSubmodules === "recursive",
              disabled: this.serverStore.saving,
              onSelect: () => {
                this.serverStore.patch(makePatch("worktreeSubmodules", "recursive"));
              },
            })
            SettingsChoiceRow({
              title: tr("Top level only", "仅顶层子模块"),
              description: tr("Skip submodules declared inside other submodules.", "跳过子模块内部嵌套声明的子模块。"),
              selected: this.serverStore.settings!.worktreeSubmodules === "top-level",
              disabled: this.serverStore.saving,
              onSelect: () => {
                this.serverStore.patch(makePatch("worktreeSubmodules", "top-level"));
              },
            })
            SettingsChoiceRow({
              title: tr("Skip", "跳过"),
              description: tr("Leave submodules empty for a setup script.", "不初始化子模块，交由初始化脚本处理。"),
              selected: this.serverStore.settings!.worktreeSubmodules === "none",
              disabled: this.serverStore.saving,
              showDivider: false,
              onSelect: () => {
                this.serverStore.patch(makePatch("worktreeSubmodules", "none"));
              },
            })
          }

        SettingsSection({
          title: tr("Worktree branch naming", "工作树分支命名")
        }) {
            SettingsChoiceRow({
              title: tr("Static prefix", "固定前缀"),
              description: tr("Add a fixed prefix like t3/ to generated branch names.", "为生成的分支添加固定前缀（如 t3/）。"),
              selected: this.serverStore.settings!.branchNamingMode === "static",
              disabled: this.serverStore.saving,
              onSelect: () => {
                this.serverStore.patch(makePatch("branchNamingMode", "static"));
              },
            })
            SettingsChoiceRow({
              title: tr("Semantic prefix", "语义化前缀"),
              description: tr(
                "Let the model choose feat/, fix/, refactor/, or another prefix.",
                "由模型按改动类型自动选择 feat/、fix/、refactor/ 等前缀。",
              ),
              selected: this.serverStore.settings!.branchNamingMode === "semantic",
              disabled: this.serverStore.saving,
              onSelect: () => {
                this.serverStore.patch(makePatch("branchNamingMode", "semantic"));
              },
            })
            SettingsChoiceRow({
              title: tr("Custom instructions", "自定义命名规则"),
              description: tr("Generate the complete branch name from your instructions.", "根据你编写的提示规则生成完整分支名。"),
              selected: this.serverStore.settings!.branchNamingMode === "custom",
              disabled: this.serverStore.saving,
              showDivider:
                this.serverStore.settings!.branchNamingMode === "static" ||
                this.serverStore.settings!.branchNamingMode === "custom",
              onSelect: () => {
                this.serverStore.patch(makePatch("branchNamingMode", "custom"));
              },
            })

            if (this.serverStore.settings!.branchNamingMode === "static") {
              Column({ space: 8 }) {
                Text(
                  tr(
                    "Use t3 or t3/ for t3/add-search. Leave empty for no prefix.",
                    "填写 t3 或 t3/ 将生成如 t3/add-search 的分支名，留空则不加前缀。",
                  ),
                )
                  .fontSize(12)
                  .fontColor(themeStore.p.muted)
                  .width("100%")
                TextInput({
                  placeholder: tr("No prefix", "无前缀"),
                  text: this.prefixDraft.length > 0 ? this.prefixDraft : this.serverStore.settings!.branchNamePrefix,
                })
                  .width("100%")
                  .height(38)
                  .fontSize(14)
                  .borderRadius(10)
                  .backgroundColor(themeStore.p.inputBackground)
                  .fontColor(themeStore.p.foreground)
                  .onChange((v: string) => {
                    this.prefixDraft = v;
                  })
                Button(tr("Save prefix", "保存前缀"))
                  .fontSize(12)
                  .height(32)
                  .borderRadius(10)
                  .backgroundColor(themeStore.p.primary)
                  .fontColor(themeStore.p.primaryForeground)
                  .enabled(!this.serverStore.saving)
                  .onClick(() => {
                    this.serverStore.patch(makePatch("branchNamePrefix", this.prefixDraft.trim()));
                  })
              }
              .width("100%")
              .padding(14)
              .alignItems(HorizontalAlign.End)
            }

            if (this.serverStore.settings!.branchNamingMode === "custom") {
              Column({ space: 8 }) {
                TextArea({
                  placeholder: tr(
                    "Use yourname/ followed by issue ID and short description.",
                    "例如：使用 姓名/ 后跟议题编号和简短英文描述。",
                  ),
                  text:
                    this.instructionsDraft.length > 0
                      ? this.instructionsDraft
                      : this.serverStore.settings!.branchNameInstructions,
                })
                  .width("100%")
                  .height(84)
                  .fontSize(13)
                  .borderRadius(10)
                  .backgroundColor(themeStore.p.inputBackground)
                  .fontColor(themeStore.p.foreground)
                  .onChange((v: string) => {
                    this.instructionsDraft = v;
                  })
                Button(tr("Save instructions", "保存规则"))
                  .fontSize(12)
                  .height(32)
                  .borderRadius(10)
                  .backgroundColor(themeStore.p.primary)
                  .fontColor(themeStore.p.primaryForeground)
                  .enabled(!this.serverStore.saving)
                  .onClick(() => {
                    this.serverStore.patch(makePatch("branchNameInstructions", this.instructionsDraft.trim()));
                  })
              }
              .width("100%")
              .padding(14)
              .alignItems(HorizontalAlign.End)
            }
          }

        SettingsSection({
          title: tr("Worktrees directory", "工作树存放目录"),
          footer: tr(
            "Optional custom base path where the server creates Git worktrees.",
            "可选自定义目录，用于存放主机创建的 Git 工作树。",
          ),
        }) {
            Row({ space: 8 }) {
              TextInput({
                placeholder: tr("Default (~/.t3/worktrees)", "默认 (~/.t3/worktrees)"),
                text:
                  this.worktreesDirDraft.length > 0
                    ? this.worktreesDirDraft
                    : this.serverStore.settings!.worktreesDirectory,
              })
                .layoutWeight(1)
                .height(38)
                .fontSize(13)
                .borderRadius(10)
                .backgroundColor(themeStore.p.inputBackground)
                .fontColor(themeStore.p.foreground)
                .onChange((v: string) => {
                  this.worktreesDirDraft = v;
                })
              Button(tr("Save", "保存"))
                .fontSize(12)
                .height(38)
                .borderRadius(10)
                .backgroundColor(themeStore.p.cardAlt)
                .fontColor(themeStore.p.foreground)
                .onClick(() => {
                  this.serverStore.patch(makePatch("worktreesDirectory", this.worktreesDirDraft.trim()));
                })
            }
            .width("100%")
            .padding(14)
          }
      }
    }
    .width("100%")
  }
}

// ============================================================
// 8. Maintenance & Access Settings Page
// ============================================================

@ComponentV2
export struct MaintenanceSettingsPage {
  @Param serverStore: ServerSettingsStore = new ServerSettingsStore();

  build() {
    Column({ space: 16 }) {
      if (this.serverStore.environmentId.length === 0 || this.serverStore.settings === null) {
        SettingsNote({
          text: tr(
            "Connect an environment to configure server updates, power, and access controls.",
            "连接开发主机后即可配置更新检查、电源管理与远程访问策略。",
          ),
        })
      } else {
        SettingsSection({
          title: tr("Server Updates & Power", "服务更新与电源管理")
        }) {
            SettingsToggleRow({
              title: tr("Check provider updates", "检查提供商更新"),
              description: tr(
                "Check installed provider CLIs for newer versions and fetch model catalog updates.",
                "检测主机已安装的 CLI 新版本，并自动拉取最新模型列表。",
              ),
              value: this.serverStore.settings!.enableProviderUpdateChecks,
              disabled: this.serverStore.saving,
              onChange: (v: boolean) => {
                this.serverStore.patch(makePatch("enableProviderUpdateChecks", v));
              },
            })
            SettingsToggleRow({
              title: tr("Continue after restart", "服务重启后自动续跑"),
              description: tr(
                "Resume interrupted threads after a server update or restart.",
                "在主机服务更新或重启后自动恢复此前中断的会话。",
              ),
              value: this.serverStore.settings!.continueThreadsAfterServerUpdate,
              disabled: this.serverStore.saving,
              onChange: (v: boolean) => {
                this.serverStore.patch(makePatch("continueThreadsAfterServerUpdate", v));
              },
            })
            SettingsToggleRow({
              title: tr("Keep awake while agents work", "智能体运行时防止主机休眠"),
              description: tr(
                "Prevent the host computer from sleeping while agents are running.",
                "当智能体执行任务期间阻止主机进入睡眠状态。",
              ),
              value: this.serverStore.settings!.keepAwakeWhileAgentsWork,
              disabled: this.serverStore.saving,
              showDivider: false,
              onChange: (v: boolean) => {
                this.serverStore.patch(makePatch("keepAwakeWhileAgentsWork", v));
              },
            })
          }

        SettingsSection({
          title: tr("Remote Access & Tunnels", "远程访问与隧道")
        }) {
            SettingsToggleRow({
              title: tr("Require device approval (T3 Connect)", "新设备接入需主机审批 (T3 Connect)"),
              description: tr(
                "Require host approval before newly linked remote devices can connect.",
                "新绑定的远程设备连接前必须在主机端确认批准。",
              ),
              value: this.serverStore.settings!.requireConnectDeviceApproval,
              disabled: this.serverStore.saving,
              onChange: (v: boolean) => {
                this.serverStore.patch(makePatch("requireConnectDeviceApproval", v));
              },
            })
            SettingsToggleRow({
              title: tr("Enable preview tunnel", "启用网页预览隧道"),
              description: tr(
                "Allow remote clients to view local dev servers through T3 preview tunnels.",
                "允许远程客户端通过 T3 预览隧道访问主机上的本地开发服务器。",
              ),
              value: this.serverStore.settings!.enablePreviewTunnel,
              disabled: this.serverStore.saving,
              showDivider: false,
              onChange: (v: boolean) => {
                this.serverStore.patch(makePatch("enablePreviewTunnel", v));
              },
            })
          }

        Button(tr("Refresh server configuration", "刷新主机配置"))
          .fontSize(14)
          .fontWeight(FontWeight.Medium)
          .width("100%")
          .height(42)
          .borderRadius(14)
          .backgroundColor(themeStore.p.cardAlt)
          .fontColor(themeStore.p.foreground)
          .border({ width: 1, color: themeStore.p.border })
          .onClick(() => {
            this.serverStore.refreshSettings();
          })
      }
    }
    .width("100%")
  }
}

// ============================================================
// 9. Labs Settings Page
// ============================================================

@ComponentV2
export struct LabsSettingsPage {
  @Param serverStore: ServerSettingsStore = new ServerSettingsStore();

  build() {
    Column({ space: 16 }) {
      if (!preferencesStore.labsWarningAccepted) {
        Column({ space: 14 }) {
          Text("⚗️")
            .fontSize(36)
          Text(tr("Labs features are not stable", "实验室功能尚处于测试阶段"))
            .fontSize(20)
            .fontWeight(FontWeight.Bold)
            .fontColor(themeStore.p.foreground)
            .textAlign(TextAlign.Center)
          Text(
            tr(
              "Features here are still being built and may change in any update. Turn on only what you want to try — you can turn any of them off anytime.",
              "这里的功能仍在迭代完善中，后续更新可能调整或变更。按需开启试用，随时可以关闭。",
            ),
          )
            .fontSize(14)
            .lineHeight(20)
            .fontColor(themeStore.p.secondary)
            .textAlign(TextAlign.Center)
          Button(tr("I understand", "我知道了"))
            .fontSize(15)
            .fontWeight(FontWeight.Bold)
            .width("100%")
            .height(44)
            .borderRadius(14)
            .backgroundColor(themeStore.p.primary)
            .fontColor(themeStore.p.primaryForeground)
            .onClick(() => {
              preferencesStore.labsWarningAccepted = true;
              preferencesStore.persist();
            })
        }
        .width("100%")
        .padding(20)
        .borderRadius(18)
        .backgroundColor(themeStore.p.groupedCard)
        .border({ width: 1, color: themeStore.p.borderSubtle })
        .alignItems(HorizontalAlign.Center)
      } else {
        SettingsSection({
          title: tr("Sidebar (Device)", "侧边栏（本机）"),
          footer: tr(
            "Group sidebar threads into collapsible project folders by default.",
            "默认将侧边栏会话按可折叠的项目文件夹分组展示。",
          ),
        }) {
            SettingsToggleRow({
              title: tr("Boring sidebar (group by project)", "经典侧边栏（按项目分组）"),
              value: preferencesStore.boringSidebarEnabled,
              showDivider: false,
              onChange: (v: boolean) => {
                preferencesStore.boringSidebarEnabled = v;
                preferencesStore.persist();
              },
            })
          }

        if (this.serverStore.settings === null) {
          SettingsNote({
            text: tr("Connect an environment to configure server-side beta features.", "连接开发主机后即可配置服务端实验特性。"),
          })
        } else {
          SettingsSection({
            title: tr("Server Betas", "服务端实验特性")
          }) {
              SettingsToggleRow({
                title: tr("Beta: Thread groups", "测试：会话分组"),
                description: tr("Keep related threads together across projects and machines.", "跨项目和跨主机聚合关联会话。"),
                value: this.serverStore.settings!.threadGroupsEnabled,
                disabled: this.serverStore.saving,
                onChange: (v: boolean) => {
                  this.serverStore.patch(makePatch("threadGroupsEnabled", v));
                },
              })
              SettingsToggleRow({
                title: tr("Beta: Fast worktree checkout", "测试：极速 Worktree 检出"),
                description: tr(
                  "Clone new worktrees from a cached checkout instead of writing every file.",
                  "从缓存副本快速克隆新工作树，避免逐文件重新写入。",
                ),
                value: this.serverStore.settings!.fastWorktreeCheckout,
                disabled: this.serverStore.saving,
                onChange: (v: boolean) => {
                  this.serverStore.patch(makePatch("fastWorktreeCheckout", v));
                },
              })
              SettingsToggleRow({
                title: tr("Beta: Background compaction", "测试：后台自动压缩上下文"),
                description: tr(
                  "Compact long thread histories in the background before context limits hit.",
                  "在触及上下文上限前于后台自动摘要压缩长对话历史。",
                ),
                value: this.serverStore.settings!.backgroundCompactionEnabled,
                disabled: this.serverStore.saving,
                onChange: (v: boolean) => {
                  this.serverStore.patch(makePatch("backgroundCompactionEnabled", v));
                },
              })
              SettingsToggleRow({
                title: tr("Beta: Workflows", "测试：多步骤工作流"),
                description: tr("Enable multi-step workflow runs on this environment.", "在当前主机上启用多步骤自动化工作流。"),
                value: this.serverStore.settings!.workflowsEnabled,
                disabled: this.serverStore.saving,
                showDivider: false,
                onChange: (v: boolean) => {
                  this.serverStore.patch(makePatch("workflowsEnabled", v));
                },
              })
            }

          SettingsSection({
            title: tr("Beta: Agent feedback", "测试：智能体问题反馈")
          }) {
              SettingsChoiceRow({
                title: tr("Off", "关闭"),
                description: tr("Agents send no feedback to the T3 team.", "智能体不向 T3 团队发送任何反馈。"),
                selected: this.serverStore.settings!.agentFeedbackMode === "off",
                disabled: this.serverStore.saving,
                onSelect: () => {
                  const inner: Record<string, Object> = {};
                  inner["mode"] = "off";
                  this.serverStore.patch(makePatch("agentFeedback", inner));
                },
              })
              SettingsChoiceRow({
                title: tr("When I ask", "经我确认后发送"),
                description: tr("Preview a short report and send only if you approve.", "生成简短报告供预览，仅在经你批准后才发送。"),
                selected: this.serverStore.settings!.agentFeedbackMode === "on-request",
                disabled: this.serverStore.saving,
                onSelect: () => {
                  const inner: Record<string, Object> = {};
                  inner["mode"] = "on-request";
                  this.serverStore.patch(makePatch("agentFeedback", inner));
                },
              })
              SettingsChoiceRow({
                title: tr("Automatic", "自动上报"),
                description: tr("Agents report T3 Code problems they hit on their own.", "智能体遇到 T3 Code 异常时自动提交问题报告。"),
                selected: this.serverStore.settings!.agentFeedbackMode === "auto",
                disabled: this.serverStore.saving,
                showDivider: false,
                onSelect: () => {
                  const inner: Record<string, Object> = {};
                  inner["mode"] = "auto";
                  this.serverStore.patch(makePatch("agentFeedback", inner));
                },
              })
            }
        }
      }
    }
    .width("100%")
  }
}

// ============================================================
// 10. Archive Settings Page
// ============================================================

@ComponentV2
export struct ArchiveSettingsPage {
  @Param serverStore: ServerSettingsStore = new ServerSettingsStore();
  @Local searchQuery: string = "";
  @Local sortOrder: "newest" | "oldest" = "newest";

  aboutToAppear(): void {
    this.serverStore.refreshArchivedThreads();
  }

  private filteredThreads(): ArchivedThreadView[] {
    const q = this.searchQuery.trim().toLowerCase();
    const out: ArchivedThreadView[] = [];
    for (let i = 0; i < this.serverStore.archivedThreads.length; i++) {
      const t = this.serverStore.archivedThreads[i];
      if (
        q.length === 0 ||
        t.title.toLowerCase().includes(q) ||
        t.projectTitle.toLowerCase().includes(q) ||
        t.branch.toLowerCase().includes(q)
      ) {
        out.push(t);
      }
    }
    out.sort((a: ArchivedThreadView, b: ArchivedThreadView) => {
      const cmp = a.archivedAt.localeCompare(b.archivedAt);
      return this.sortOrder === "newest" ? -cmp : cmp;
    });
    return out;
  }

  build() {
    Column({ space: 14 }) {
      if (this.serverStore.environmentId.length === 0) {
        SettingsNote({
          text: tr("Connect an environment to view and restore archived threads.", "连接开发主机后即可查看与恢复已归档会话。"),
        })
      } else {
        Row({ space: 8 }) {
          TextInput({ placeholder: tr("Search archived threads…", "搜索已归档会话…"), text: this.searchQuery })
            .layoutWeight(1)
            .height(38)
            .fontSize(14)
            .borderRadius(12)
            .backgroundColor(themeStore.p.inputBackground)
            .fontColor(themeStore.p.foreground)
            .placeholderColor(themeStore.p.placeholder)
            .onChange((v: string) => {
              this.searchQuery = v;
            })
          Button(this.sortOrder === "newest" ? tr("Newest", "最新优先") : tr("Oldest", "最早优先"))
            .fontSize(12)
            .height(38)
            .borderRadius(12)
            .backgroundColor(themeStore.p.cardAlt)
            .fontColor(themeStore.p.foreground)
            .onClick(() => {
              this.sortOrder = this.sortOrder === "newest" ? "oldest" : "newest";
            })
          Button("↻")
            .fontSize(15)
            .width(38)
            .height(38)
            .padding(0)
            .borderRadius(12)
            .backgroundColor(themeStore.p.cardAlt)
            .fontColor(themeStore.p.foreground)
            .onClick(() => {
              this.serverStore.refreshArchivedThreads();
            })
        }
        .width("100%")

        SettingsSection({
          title: tr(
            `Archived Threads (${this.filteredThreads().length})`,
            `已归档会话 (${this.filteredThreads().length})`,
          ),
        }) {
            if (this.filteredThreads().length === 0) {
              Text(
                this.serverStore.loading
                  ? tr("Loading archived threads…", "正在加载已归档会话…")
                  : tr("No archived threads on this environment.", "当前环境暂无已归档会话。"),
              )
                .fontSize(14)
                .fontColor(themeStore.p.muted)
                .padding(14)
                .width("100%")
            } else {
              ForEach(
                this.filteredThreads(),
                (t: ArchivedThreadView, idx: number) => {
                  Column({ space: 0 }) {
                    Row({ space: 10 }) {
                      Column({ space: 2 }) {
                        Text(t.title)
                          .fontSize(14)
                          .fontWeight(FontWeight.Medium)
                          .fontColor(themeStore.p.foreground)
                          .maxLines(1)
                          .textOverflow({ overflow: TextOverflow.Ellipsis })
                        Text(t.branch.length > 0 ? `${t.projectTitle} · ⎇ ${t.branch}` : t.projectTitle)
                          .fontSize(12)
                          .fontColor(themeStore.p.muted)
                      }
                      .alignItems(HorizontalAlign.Start)
                      .layoutWeight(1)

                      Button(tr("Restore", "恢复"))
                        .fontSize(12)
                        .height(30)
                        .borderRadius(10)
                        .backgroundColor(themeStore.p.primary)
                        .fontColor(themeStore.p.primaryForeground)
                        .onClick(() => {
                          this.serverStore.unarchiveThread(t.id);
                        })

                      Button(tr("Delete", "删除"))
                        .fontSize(12)
                        .height(30)
                        .borderRadius(10)
                        .backgroundColor(themeStore.p.dangerBackground)
                        .fontColor(themeStore.p.danger)
                        .onClick(() => {
                          this.serverStore.deleteArchivedThread(t.id);
                        })
                    }
                    .width("100%")
                    .padding({ left: 14, right: 12, top: 10, bottom: 10 })

                    if (idx < this.filteredThreads().length - 1) {
                      Divider().color(themeStore.p.borderSubtle).margin({ left: 14 })
                    }
                  }
                },
                (t: ArchivedThreadView) => `${t.id}-${activeLanguage()}`,
              )
            }
          }
      }
    }
    .width("100%")
  }
}

// ============================================================
// 11. About, Client Storage, Diagnostics, Licenses & Legal Page
// ============================================================

@ComponentV2
export struct AboutSettingsPage {
  @Param serverStore: ServerSettingsStore = new ServerSettingsStore();
  @Param environments: EnvironmentSummary[] = [];
  @Local confirmClearCache: boolean = false;
  @Local showDiagnosticsText: boolean = false;
  @Local showLicenses: boolean = false;

  aboutToAppear(): void {
    this.serverStore.refreshCacheAndDiagnostics();
  }

  build() {
    Column({ space: 16 }) {
      SettingsSection({
        title: tr("App", "应用信息"),
        footer: tr(
          "T3 Code for HarmonyOS Next, built natively on ArkUI V2. Shares @t3tools/client-runtime with the official clients.",
          "T3 Code 鸿蒙原生客户端，基于 ArkUI V2 构建，与官方客户端共享 @t3tools/client-runtime 通信内核。",
        ),
      }) {
          Row() {
            Text(tr("Version", "版本号")).fontSize(15).fontColor(themeStore.p.foreground).layoutWeight(1)
            Text("1.0.0").fontSize(14).fontColor(themeStore.p.muted)
          }
          .width("100%")
          .padding({ left: 14, right: 14, top: 12, bottom: 12 })

          Divider().color(themeStore.p.borderSubtle).margin({ left: 14 })

          Row() {
            Text(tr("Renderer", "渲染引擎")).fontSize(15).fontColor(themeStore.p.foreground).layoutWeight(1)
            Text(tr("ArkUI V2 Native", "ArkUI V2 原生渲染")).fontSize(14).fontColor(themeStore.p.muted)
          }
          .width("100%")
          .padding({ left: 14, right: 14, top: 12, bottom: 12 })

          Divider().color(themeStore.p.borderSubtle).margin({ left: 14 })

          Row() {
            Text(tr("Runtime Kernel", "运行内核")).fontSize(15).fontColor(themeStore.p.foreground).layoutWeight(1)
            Text("ArkJS + @t3tools/client-runtime").fontSize(13).fontColor(themeStore.p.muted)
          }
          .width("100%")
          .padding({ left: 14, right: 14, top: 12, bottom: 12 })
        }

      if (this.environments.length > 0) {
        SettingsSection({
          title: tr("Environments", "已连接环境")
        }) {
            ForEach(this.environments, (env: EnvironmentSummary, idx: number) => {
              Column({ space: 0 }) {
                Row() {
                  Text(env.label.length > 0 ? env.label : env.environmentId)
                    .fontSize(15)
                    .fontColor(themeStore.p.foreground)
                    .layoutWeight(1)
                  Text(
                    env.environmentId === this.serverStore.environmentId &&
                    this.serverStore.settings !== null &&
                    this.serverStore.settings.serverVersion.length > 0
                      ? `T3 Code ${this.serverStore.settings.serverVersion}`
                      : localizeEnvPhase(env.phase),
                  )
                    .fontSize(13)
                    .fontColor(themeStore.p.muted)
                }
                .width("100%")
                .padding({ left: 14, right: 14, top: 11, bottom: 11 })

                if (idx < this.environments.length - 1) {
                  Divider().color(themeStore.p.borderSubtle).margin({ left: 14 })
                }
              }
            }, (env: EnvironmentSummary) => `${env.environmentId}-${env.phase}-${activeLanguage()}`)
          }
      }

      // ---- Client Storage ----
      SettingsSection({
        title: tr("Client Storage", "本地缓存与存储"),
        footer: tr(
          "Caches thread lists and server configs locally so screens paint immediately. Clearing cache keeps environments, sign-ins, and settings.",
          "在本地缓存会话列表和主机配置以加速首屏渲染。清理缓存不会丢失已连接主机、登录态或偏好设置。",
        ),
      }) {
          Row({ space: 10 }) {
            Column({ space: 2 }) {
              Text(tr("Local sandbox cache", "本地沙箱缓存"))
                .fontSize(15)
                .fontWeight(FontWeight.Medium)
                .fontColor(themeStore.p.foreground)
              Text(formatByteSize(this.serverStore.cacheSizeBytes))
                .fontSize(13)
                .fontColor(themeStore.p.muted)
            }
            .alignItems(HorizontalAlign.Start)
            .layoutWeight(1)

            Button(this.confirmClearCache ? tr("Tap again to clear", "再次点击确认清理") : tr("Clear Cache", "清理缓存"))
              .fontSize(12)
              .height(34)
              .borderRadius(10)
              .backgroundColor(themeStore.p.dangerBackground)
              .fontColor(themeStore.p.danger)
              .onClick(() => {
                if (this.confirmClearCache) {
                  this.confirmClearCache = false;
                  this.serverStore.clearCache();
                } else {
                  this.confirmClearCache = true;
                }
              })
          }
          .width("100%")
          .padding(14)
        }

      // ---- Diagnostics ----
      SettingsSection({
        title: tr("Diagnostics", "运行诊断")
      }) {
          Column({ space: 10 }) {
            Row({ space: 8 }) {
              Button(this.showDiagnosticsText ? tr("Hide Report", "收起报告") : tr("View Diagnostics", "查看诊断报告"))
                .fontSize(13)
                .height(34)
                .borderRadius(10)
                .layoutWeight(1)
                .backgroundColor(themeStore.p.cardAlt)
                .fontColor(themeStore.p.foreground)
                .onClick(() => {
                  this.serverStore.refreshCacheAndDiagnostics();
                  this.showDiagnosticsText = !this.showDiagnosticsText;
                })
              Button(tr("Copy Report", "复制报告"))
                .fontSize(13)
                .height(34)
                .borderRadius(10)
                .layoutWeight(1)
                .backgroundColor(themeStore.p.primary)
                .fontColor(themeStore.p.primaryForeground)
                .onClick(() => {
                  this.serverStore.copyDiagnostics();
                })
            }
            .width("100%")

            if (this.showDiagnosticsText && this.serverStore.diagnosticsReport.length > 0) {
              Text(this.serverStore.diagnosticsReport)
                .fontSize(11)
                .lineHeight(16)
                .fontFamily("monospace")
                .fontColor(themeStore.p.codeForeground)
                .width("100%")
                .padding(10)
                .borderRadius(10)
                .backgroundColor(themeStore.p.codeBackground)
                .copyOption(CopyOptions.LocalDevice)
            }
          }
          .width("100%")
          .padding(14)
        }

      // ---- Open Source Licenses & Legal ----
      SettingsSection({
        title: tr("Licenses & Legal", "开源许可与法律条款")
      }) {
          Column({ space: 0 }) {
            Row() {
              Text(tr("Open source licenses", "开源组件许可证"))
                .fontSize(15)
                .fontColor(themeStore.p.foreground)
                .layoutWeight(1)
              Text(this.showLicenses ? tr("Hide", "收起") : tr("Show ›", "查看 ›"))
                .fontSize(13)
                .fontColor(themeStore.p.muted)
            }
            .width("100%")
            .padding({ left: 14, right: 14, top: 12, bottom: 12 })
            .onClick(() => {
              this.showLicenses = !this.showLicenses;
            })

            if (this.showLicenses) {
              Text(
                "@t3tools/client-runtime · @t3tools/contracts · @t3tools/shared · Effect (MIT) · @noble/curves (MIT) · @noble/hashes (MIT) · remark / unified (MIT)",
              )
                .fontSize(12)
                .lineHeight(18)
                .fontColor(themeStore.p.secondary)
                .padding({ left: 14, right: 14, bottom: 12 })
                .width("100%")
            }

            Divider().color(themeStore.p.borderSubtle).margin({ left: 14 })

            Row() {
              Text(tr("Legal & Privacy Policy (t3.codes/legal)", "法律声明与隐私政策 (t3.codes/legal)"))
                .fontSize(15)
                .fontColor(themeStore.p.primary)
                .layoutWeight(1)
              Text("↗")
                .fontSize(14)
                .fontColor(themeStore.p.primary)
            }
            .width("100%")
            .padding({ left: 14, right: 14, top: 12, bottom: 12 })
            .onClick(() => {
              T3RuntimeClient.shared().openExternalUrl("https://t3.codes/legal").catch(() => undefined);
            })
          }
        }
    }
    .width("100%")
  }
}
