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
  preferencesStore,
  ServerSettingsStore,
  T3RuntimeClient,
  themeStore,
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
    if (!p.enabled) return "Turned off";
    if (!p.installed) return "Not installed";
    if (p.authStatus === "authenticated") return "Signed in";
    if (p.authStatus === "unauthenticated") return "Not signed in";
    return p.authStatus.length > 0 ? p.authStatus : "Ready";
  }

  build() {
    Column({ space: 16 }) {
      if (this.serverStore.environmentId.length === 0) {
        SettingsNote({ text: "Connect an environment first to inspect and manage its AI providers." })
      } else if (this.serverStore.settings === null) {
        SettingsNote({
          text: this.serverStore.loading ? "Loading providers from server…" : "No provider configuration loaded yet.",
        })
      } else {
        Row({ space: 8 }) {
          Text(`${this.serverStore.settings.providers.length} configured providers`)
            .fontSize(13)
            .fontColor(themeStore.p.muted)
            .layoutWeight(1)
          Button(this.serverStore.saving ? "Refreshing…" : "Refresh")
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
          title: "Provider accounts"
        }) {
            if (this.serverStore.settings !== null && this.serverStore.settings.providers.length === 0) {
              Text("No providers advertised by this server.")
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
                          Text(`${p.driver} · ${this.statusLabel(p)} · ${p.modelCount} models`)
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
                            ? `Account: ${p.authEmail} (tap to hide)`
                            : "Account: ••••••@•••••• (tap to reveal)",
                        )
                          .fontSize(12)
                          .fontColor(themeStore.p.secondary)
                          .onClick(() => {
                            this.toggleEmailReveal(p.instanceId);
                          })
                      }

                      if (p.defaultModel.length > 0) {
                        Text(`Default model: ${p.defaultModel}`)
                          .fontSize(11)
                          .fontFamily("monospace")
                          .fontColor(themeStore.p.muted)
                      }

                      Row({ space: 8 }) {
                        if (p.canAuthenticate && p.enabled && p.installed) {
                          Button(p.authStatus === "authenticated" ? "Change account" : "Sign in")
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
                          Button("Sign out")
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
                          Button("Docs")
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
                (p: ServerProviderStatusView) => `${p.instanceId}-${p.authStatus}-${p.enabled ? 1 : 0}-${this.isEmailRevealed(p.instanceId) ? 1 : 0}`,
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
        SettingsNote({ text: "Connect an environment to change its thread defaults and auto-settle rules." })
      } else if (this.s() === null) {
        SettingsNote({
          text: this.serverStore.loading ? "Loading server settings…" : "Server settings unavailable.",
        })
      } else {
        if (this.s()!.managedOrganization.length > 0) {
          SettingsNote({
            text: `Some settings are managed by ${this.s()!.managedOrganization}.`,
          })
        }

        SettingsSection({
          title: "Default workspace"
        }) {
            SettingsChoiceRow({
              title: "Inherit",
              description: "Use the repository's t3.json, or the current checkout.",
              selected: this.s()!.defaultThreadEnvMode === "",
              disabled: this.serverStore.saving,
              onSelect: () => {
                this.serverStore.patch(makePatch("defaultThreadEnvMode", null));
              },
            })
            SettingsChoiceRow({
              title: "Current checkout",
              description: "Start new threads in the existing workspace.",
              selected: this.s()!.defaultThreadEnvMode === "local",
              disabled: this.serverStore.saving,
              onSelect: () => {
                this.serverStore.patch(makePatch("defaultThreadEnvMode", "local"));
              },
            })
            SettingsChoiceRow({
              title: "New worktree",
              description: "Give each new thread a separate Git worktree checkout.",
              selected: this.s()!.defaultThreadEnvMode === "worktree",
              disabled: this.serverStore.saving,
              showDivider: false,
              onSelect: () => {
                this.serverStore.patch(makePatch("defaultThreadEnvMode", "worktree"));
              },
            })
          }

        SettingsSection({
          title: "Default permissions"
        }) {
            SettingsChoiceRow({
              title: "Supervised",
              description: "Ask before commands and file changes.",
              selected: this.s()!.defaultRuntimeMode === "approval-required",
              disabled: this.serverStore.saving,
              onSelect: () => {
                this.serverStore.patch(makePatch("defaultRuntimeMode", "approval-required"));
              },
            })
            SettingsChoiceRow({
              title: "Auto-accept edits",
              description: "Auto-approve edits, ask before other actions.",
              selected: this.s()!.defaultRuntimeMode === "auto-accept-edits",
              disabled: this.serverStore.saving,
              onSelect: () => {
                this.serverStore.patch(makePatch("defaultRuntimeMode", "auto-accept-edits"));
              },
            })
            SettingsChoiceRow({
              title: "Auto",
              description: "Supported providers approve routine actions; others still ask.",
              selected: this.s()!.defaultRuntimeMode === "auto",
              disabled: this.serverStore.saving,
              onSelect: () => {
                this.serverStore.patch(makePatch("defaultRuntimeMode", "auto"));
              },
            })
            SettingsChoiceRow({
              title: "Full access",
              description: "Allow commands and edits without prompts.",
              selected: this.s()!.defaultRuntimeMode === "full-access",
              disabled: this.serverStore.saving,
              showDivider: false,
              onSelect: () => {
                this.serverStore.patch(makePatch("defaultRuntimeMode", "full-access"));
              },
            })
          }

        SettingsSection({
          title: "Response streaming"
        }) {
            SettingsChoiceRow({
              title: "Finished paragraphs",
              description: "Show each paragraph or code block as it completes.",
              selected: this.s()!.responseStreamingMode === "paragraph",
              disabled: this.serverStore.saving,
              onSelect: () => {
                this.serverStore.patch(makePatch("responseStreamingMode", "paragraph"));
              },
            })
            SettingsChoiceRow({
              title: "After the turn",
              description: "Show the full answer once the agent finishes its turn.",
              selected: this.s()!.responseStreamingMode === "turn",
              disabled: this.serverStore.saving,
              showDivider: false,
              onSelect: () => {
                this.serverStore.patch(makePatch("responseStreamingMode", "turn"));
              },
            })
          }

        SettingsSection({
          title: "Preview browser & Suggestions"
        }) {
            SettingsToggleRow({
              title: "Agent browser access",
              description: "Allow agents to drive the in-app preview browser.",
              value: this.s()!.enableAgentBrowserAccess,
              disabled: this.serverStore.saving,
              onChange: (v: boolean) => {
                this.serverStore.patch(makePatch("enableAgentBrowserAccess", v));
              },
            })
            SettingsToggleRow({
              title: "Prompt suggestions",
              description: "Generate contextual follow-up prompt chips after turns.",
              value: this.s()!.promptSuggestionsEnabled,
              disabled: this.serverStore.saving,
              showDivider: false,
              onChange: (v: boolean) => {
                this.serverStore.patch(makePatch("promptSuggestionsEnabled", v));
              },
            })
          }

        SettingsSection({
          title: "Usage limits"
        }) {
            SettingsToggleRow({
              title: "Resume after usage limits",
              description: "Automatically resume threads when provider rate limits reset.",
              value: this.s()!.autoResumeLimitedThreads,
              disabled: this.serverStore.saving,
              onChange: (v: boolean) => {
                this.serverStore.patch(makePatch("autoResumeLimitedThreads", v));
              },
            })
            SettingsToggleRow({
              title: "Snooze until limits reset",
              description: "Snooze threads until their provider usage limits reset.",
              value: this.s()!.snoozeLimitedThreads,
              disabled: this.serverStore.saving,
              showDivider: false,
              onChange: (v: boolean) => {
                this.serverStore.patch(makePatch("snoozeLimitedThreads", v));
              },
            })
          }

        SettingsSection({
          title: "Auto-settle"
        }) {
            SettingsToggleRow({
              title: "Auto-settle merged threads",
              description: "Automatically settle threads when their pull request is merged.",
              value: this.s()!.sidebarAutoSettleOnMerge,
              disabled: this.serverStore.saving,
              onChange: (v: boolean) => {
                this.serverStore.patch(makePatch("sidebarAutoSettleOnMerge", v));
              },
            })
            SettingsToggleRow({
              title: "Keep threads with open PRs",
              value: this.s()!.sidebarAutoSettleKeepPullRequests,
              disabled: this.serverStore.saving,
              onChange: (v: boolean) => {
                this.serverStore.patch(makePatch("sidebarAutoSettleKeepPullRequests", v));
              },
            })
            SettingsToggleRow({
              title: "Auto-settle inactive threads",
              value: this.s()!.sidebarAutoSettleAfterDays !== null,
              disabled: this.serverStore.saving,
              showDivider: this.s()!.sidebarAutoSettleAfterDays !== null,
              onChange: (v: boolean) => {
                this.serverStore.patch(makePatch("sidebarAutoSettleAfterDays", v ? 7 : null));
              },
            })
            if (this.s()!.sidebarAutoSettleAfterDays !== null) {
              SettingsStepperRow({
                title: "Inactive days",
                valueLabel: `${this.s()!.sidebarAutoSettleAfterDays} d`,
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
        SettingsNote({ text: "Connect an environment to view and create scheduled agent tasks." })
      } else {
        Row({ space: 8 }) {
          Text(`${this.serverStore.scheduledTasks.length} scheduled tasks`)
            .fontSize(13)
            .fontColor(themeStore.p.muted)
            .layoutWeight(1)
          Button(this.showCreateForm ? "Cancel" : "+ New Task")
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
            title: "New scheduled task"
          }) {
              Column({ space: 10 }) {
                TextInput({ placeholder: "Task title (e.g. Daily test sweep)", text: this.titleDraft })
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

                TextArea({ placeholder: "Prompt sent to the agent when this task runs…", text: this.promptDraft })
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
                  Button("Daily")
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
                  Button("Every N min")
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
                    title: "Interval",
                    valueLabel: `${this.intervalMinutes}m`,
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

                Button("Create Scheduled Task")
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
          title: "Automations"
        }) {
            if (this.serverStore.scheduledTasks.length === 0) {
              Text("No scheduled tasks configured on this computer yet.")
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
                        Text(task.enabled ? "Active" : "Paused")
                          .fontSize(11)
                          .fontWeight(FontWeight.Bold)
                          .fontColor(task.enabled ? themeStore.p.online : themeStore.p.muted)
                      }
                      .width("100%")

                      Text(`${task.scheduleSummary} · ${task.threadMode}`)
                        .fontSize(12)
                        .fontColor(themeStore.p.secondary)

                      if (task.lastRunError.length > 0) {
                        Text(`Last run error: ${task.lastRunError}`)
                          .fontSize(12)
                          .fontColor(themeStore.p.danger)
                      }

                      Row({ space: 8 }) {
                        Button("Run now")
                          .fontSize(12)
                          .height(30)
                          .borderRadius(10)
                          .backgroundColor(themeStore.p.primary)
                          .fontColor(themeStore.p.primaryForeground)
                          .onClick(() => {
                            this.serverStore.runTaskNow(task.id);
                          })
                        Button(task.enabled ? "Pause" : "Resume")
                          .fontSize(12)
                          .height(30)
                          .borderRadius(10)
                          .backgroundColor(themeStore.p.cardAlt)
                          .fontColor(themeStore.p.foreground)
                          .onClick(() => {
                            this.serverStore.setTaskEnabled(task.id, !task.enabled);
                          })
                        Button("Delete")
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
                (task: ScheduledTaskView) => `${task.id}-${task.enabled ? 1 : 0}-${task.lastRunError}`,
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
        SettingsNote({ text: "Connect an environment to view and toggle its MCP servers and skills." })
      } else {
        SettingsSection({
          title: "MCP Gateway",
          footer: "Expose T3's managed MCP server gateway to agent sessions on this environment."
        }) {
            SettingsToggleRow({
              title: "Enable MCP Gateway",
              value: this.serverStore.settings!.mcpGatewayEnabled,
              disabled: this.serverStore.saving,
              showDivider: false,
              onChange: (v: boolean) => {
                this.serverStore.patch(makePatch("mcpGatewayEnabled", v));
              },
            })
          }

        SettingsSection({
          title: `Configured MCP Servers (${this.serverStore.settings.mcpServers.length})`
        }) {
            if (this.serverStore.settings!.mcpServers.length === 0) {
              Text("No custom MCP servers registered in T3 settings on this computer.")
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
                    description: srv.target.length > 0 ? srv.target : "Configured on host",
                    value: !srv.disabledForAgents && srv.enabled,
                    disabled: this.serverStore.saving,
                    showDivider: idx < this.serverStore.settings!.mcpServers.length - 1,
                    onChange: (on: boolean) => {
                      this.serverStore.toggleAgentMcpServer(srv.name, !on);
                    },
                  })
                },
                (srv: McpServerView) => `${srv.name}-${srv.disabledForAgents ? 0 : 1}`,
              )
            }
          }

        if (this.serverStore.settings.disabledSkills.length > 0) {
          SettingsSection({
            title: `Disabled Skills (${this.serverStore.settings.disabledSkills.length})`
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
        SettingsNote({ text: "Connect an environment to manage its projects and checkouts." })
      } else {
        Row({ space: 8 }) {
          Text(`${this.projects.length} projects on connected computer`)
            .fontSize(13)
            .fontColor(themeStore.p.muted)
            .layoutWeight(1)
          Button(this.showAddForm ? "Cancel" : "+ Add Project")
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
            title: "Add project folder"
          }) {
              Column({ space: 10 }) {
                TextInput({ placeholder: "Project display name", text: this.newTitle })
                  .width("100%")
                  .height(40)
                  .fontSize(14)
                  .borderRadius(12)
                  .backgroundColor(themeStore.p.inputBackground)
                  .fontColor(themeStore.p.foreground)
                  .onChange((v: string) => {
                    this.newTitle = v;
                  })
                TextInput({ placeholder: "Absolute folder path on host (e.g. D:\\code\\my-app)", text: this.newPath })
                  .width("100%")
                  .height(40)
                  .fontSize(14)
                  .borderRadius(12)
                  .backgroundColor(themeStore.p.inputBackground)
                  .fontColor(themeStore.p.foreground)
                  .onChange((v: string) => {
                    this.newPath = v;
                  })
                Button("Add Project")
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
          title: "Projects"
        }) {
            if (this.projects.length === 0) {
              Text("No projects found on this environment.")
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
                        TextInput({ placeholder: "New title", text: this.renameDraft })
                          .layoutWeight(1)
                          .height(36)
                          .fontSize(13)
                          .borderRadius(10)
                          .backgroundColor(themeStore.p.inputBackground)
                          .fontColor(themeStore.p.foreground)
                          .onChange((v: string) => {
                            this.renameDraft = v;
                          })
                        Button("Save")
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
                      Button("Rename")
                        .fontSize(12)
                        .height(30)
                        .borderRadius(10)
                        .backgroundColor(themeStore.p.cardAlt)
                        .fontColor(themeStore.p.foreground)
                        .onClick(() => {
                          this.editingProjectId = this.editingProjectId === proj.id ? "" : proj.id;
                          this.renameDraft = proj.title;
                        })
                      Button("Pin")
                        .fontSize(12)
                        .height(30)
                        .borderRadius(10)
                        .backgroundColor(themeStore.p.cardAlt)
                        .fontColor(themeStore.p.foreground)
                        .onClick(() => {
                          this.serverStore.updateProject(proj.id, { pinned: true });
                        })
                      Button(this.confirmingDeleteId === proj.id ? "Tap again to remove" : "Remove")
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
              }, (proj: ProjectRow) => `${proj.id}-${this.editingProjectId === proj.id ? 1 : 0}-${this.confirmingDeleteId === proj.id ? 1 : 0}`)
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
        SettingsNote({ text: "Connect an environment to configure Git, Pull Requests, and clone settings." })
      } else {
        SettingsSection({
          title: "Pull requests"
        }) {
            SettingsToggleRow({
              title: "Remove agent credits when merging",
              description: "Strip agent co-author credits from merge and squash commits on hosts that support it.",
              value: this.serverStore.settings!.removeAgentCreditsOnMerge,
              disabled: this.serverStore.saving,
              onChange: (v: boolean) => {
                this.serverStore.patch(makePatch("removeAgentCreditsOnMerge", v));
              },
            })
            SettingsToggleRow({
              title: "Review guides",
              description: "Generate structured AI review summaries for pull requests.",
              value: this.serverStore.settings!.reviewGuidesEnabled,
              disabled: this.serverStore.saving,
              showDivider: false,
              onChange: (v: boolean) => {
                this.serverStore.patch(makePatch("reviewGuidesEnabled", v));
              },
            })
          }

        SettingsSection({
          title: "Default merge method"
        }) {
            SettingsChoiceRow({
              title: "Repository default",
              selected: this.serverStore.settings!.pullRequestMergeMethod === "",
              disabled: this.serverStore.saving,
              onSelect: () => {
                this.serverStore.patch(makePatch("pullRequestMergeMethod", null));
              },
            })
            SettingsChoiceRow({
              title: "Squash and merge",
              selected: this.serverStore.settings!.pullRequestMergeMethod === "squash",
              disabled: this.serverStore.saving,
              onSelect: () => {
                this.serverStore.patch(makePatch("pullRequestMergeMethod", "squash"));
              },
            })
            SettingsChoiceRow({
              title: "Create merge commit",
              selected: this.serverStore.settings!.pullRequestMergeMethod === "merge",
              disabled: this.serverStore.saving,
              onSelect: () => {
                this.serverStore.patch(makePatch("pullRequestMergeMethod", "merge"));
              },
            })
            SettingsChoiceRow({
              title: "Rebase and merge",
              selected: this.serverStore.settings!.pullRequestMergeMethod === "rebase",
              disabled: this.serverStore.saving,
              showDivider: false,
              onSelect: () => {
                this.serverStore.patch(makePatch("pullRequestMergeMethod", "rebase"));
              },
            })
          }

        SettingsSection({
          title: "Default branch & Clones"
        }) {
            SettingsToggleRow({
              title: "Automatically pull default branch",
              description: "Keep the default branch up to date when there are no local changes.",
              value: this.serverStore.settings!.defaultAutoPull,
              disabled: this.serverStore.saving,
              onChange: (v: boolean) => {
                this.serverStore.patch(makePatch("defaultAutoPull", v));
              },
            })
            SettingsToggleRow({
              title: "Clone into host folders (ghq layout)",
              description: "Place clones under host/owner/repo inside the base folder.",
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
        SettingsNote({ text: "Connect an environment to configure Git worktrees and branch naming." })
      } else {
        SettingsSection({
          title: "New worktrees"
        }) {
            SettingsToggleRow({
              title: "Start from remote",
              description:
                "Use the latest commit of the base branch's tracked remote branch; falls back to local branch if missing.",
              value: this.serverStore.settings!.newWorktreesStartFromOrigin,
              disabled: this.serverStore.saving,
              showDivider: false,
              onChange: (v: boolean) => {
                this.serverStore.patch(makePatch("newWorktreesStartFromOrigin", v));
              },
            })
          }

        SettingsSection({
          title: "Worktree submodules"
        }) {
            SettingsChoiceRow({
              title: "Inherit",
              description: "Use repository t3.json, or initialize recursively.",
              selected: this.serverStore.settings!.worktreeSubmodules === "",
              disabled: this.serverStore.saving,
              onSelect: () => {
                this.serverStore.patch(makePatch("worktreeSubmodules", null));
              },
            })
            SettingsChoiceRow({
              title: "Recursive",
              description: "Initialize nested submodules too.",
              selected: this.serverStore.settings!.worktreeSubmodules === "recursive",
              disabled: this.serverStore.saving,
              onSelect: () => {
                this.serverStore.patch(makePatch("worktreeSubmodules", "recursive"));
              },
            })
            SettingsChoiceRow({
              title: "Top level only",
              description: "Skip submodules declared inside other submodules.",
              selected: this.serverStore.settings!.worktreeSubmodules === "top-level",
              disabled: this.serverStore.saving,
              onSelect: () => {
                this.serverStore.patch(makePatch("worktreeSubmodules", "top-level"));
              },
            })
            SettingsChoiceRow({
              title: "Skip",
              description: "Leave submodules empty for a setup script.",
              selected: this.serverStore.settings!.worktreeSubmodules === "none",
              disabled: this.serverStore.saving,
              showDivider: false,
              onSelect: () => {
                this.serverStore.patch(makePatch("worktreeSubmodules", "none"));
              },
            })
          }

        SettingsSection({
          title: "Worktree branch naming"
        }) {
            SettingsChoiceRow({
              title: "Static prefix",
              description: "Add a fixed prefix like t3/ to generated branch names.",
              selected: this.serverStore.settings!.branchNamingMode === "static",
              disabled: this.serverStore.saving,
              onSelect: () => {
                this.serverStore.patch(makePatch("branchNamingMode", "static"));
              },
            })
            SettingsChoiceRow({
              title: "Semantic prefix",
              description: "Let the model choose feat/, fix/, refactor/, or another prefix.",
              selected: this.serverStore.settings!.branchNamingMode === "semantic",
              disabled: this.serverStore.saving,
              onSelect: () => {
                this.serverStore.patch(makePatch("branchNamingMode", "semantic"));
              },
            })
            SettingsChoiceRow({
              title: "Custom instructions",
              description: "Generate the complete branch name from your instructions.",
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
                Text("Use t3 or t3/ for t3/add-search. Leave empty for no prefix.")
                  .fontSize(12)
                  .fontColor(themeStore.p.muted)
                  .width("100%")
                TextInput({
                  placeholder: "No prefix",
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
                Button("Save prefix")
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
                  placeholder: "Use yourname/ followed by issue ID and short description.",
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
                Button("Save instructions")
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
          title: "Worktrees directory",
          footer: "Optional custom base path where the server creates Git worktrees."
        }) {
            Row({ space: 8 }) {
              TextInput({
                placeholder: "Default (~/.t3/worktrees)",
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
              Button("Save")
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
        SettingsNote({ text: "Connect an environment to configure server updates, power, and access controls." })
      } else {
        SettingsSection({
          title: "Server Updates & Power"
        }) {
            SettingsToggleRow({
              title: "Check provider updates",
              description: "Check installed provider CLIs for newer versions and fetch model catalog updates.",
              value: this.serverStore.settings!.enableProviderUpdateChecks,
              disabled: this.serverStore.saving,
              onChange: (v: boolean) => {
                this.serverStore.patch(makePatch("enableProviderUpdateChecks", v));
              },
            })
            SettingsToggleRow({
              title: "Continue after restart",
              description: "Resume interrupted threads after a server update or restart.",
              value: this.serverStore.settings!.continueThreadsAfterServerUpdate,
              disabled: this.serverStore.saving,
              onChange: (v: boolean) => {
                this.serverStore.patch(makePatch("continueThreadsAfterServerUpdate", v));
              },
            })
            SettingsToggleRow({
              title: "Keep awake while agents work",
              description: "Prevent the host computer from sleeping while agents are running.",
              value: this.serverStore.settings!.keepAwakeWhileAgentsWork,
              disabled: this.serverStore.saving,
              showDivider: false,
              onChange: (v: boolean) => {
                this.serverStore.patch(makePatch("keepAwakeWhileAgentsWork", v));
              },
            })
          }

        SettingsSection({
          title: "Remote Access & Tunnels"
        }) {
            SettingsToggleRow({
              title: "Require device approval (T3 Connect)",
              description: "Require host approval before newly linked remote devices can connect.",
              value: this.serverStore.settings!.requireConnectDeviceApproval,
              disabled: this.serverStore.saving,
              onChange: (v: boolean) => {
                this.serverStore.patch(makePatch("requireConnectDeviceApproval", v));
              },
            })
            SettingsToggleRow({
              title: "Enable preview tunnel",
              description: "Allow remote clients to view local dev servers through T3 preview tunnels.",
              value: this.serverStore.settings!.enablePreviewTunnel,
              disabled: this.serverStore.saving,
              showDivider: false,
              onChange: (v: boolean) => {
                this.serverStore.patch(makePatch("enablePreviewTunnel", v));
              },
            })
          }

        Button("Refresh server configuration")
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
          Text("Labs features are not stable")
            .fontSize(20)
            .fontWeight(FontWeight.Bold)
            .fontColor(themeStore.p.foreground)
            .textAlign(TextAlign.Center)
          Text(
            "Features here are still being built and may change in any update. Turn on only what you want to try — you can turn any of them off anytime.",
          )
            .fontSize(14)
            .lineHeight(20)
            .fontColor(themeStore.p.secondary)
            .textAlign(TextAlign.Center)
          Button("I understand")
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
          title: "Sidebar (Device)",
          footer: "Group sidebar threads into collapsible project folders by default."
        }) {
            SettingsToggleRow({
              title: "Boring sidebar (group by project)",
              value: preferencesStore.boringSidebarEnabled,
              showDivider: false,
              onChange: (v: boolean) => {
                preferencesStore.boringSidebarEnabled = v;
                preferencesStore.persist();
              },
            })
          }

        if (this.serverStore.settings === null) {
          SettingsNote({ text: "Connect an environment to configure server-side beta features." })
        } else {
          SettingsSection({
            title: "Server Betas"
          }) {
              SettingsToggleRow({
                title: "Beta: Thread groups",
                description: "Keep related threads together across projects and machines.",
                value: this.serverStore.settings!.threadGroupsEnabled,
                disabled: this.serverStore.saving,
                onChange: (v: boolean) => {
                  this.serverStore.patch(makePatch("threadGroupsEnabled", v));
                },
              })
              SettingsToggleRow({
                title: "Beta: Fast worktree checkout",
                description: "Clone new worktrees from a cached checkout instead of writing every file.",
                value: this.serverStore.settings!.fastWorktreeCheckout,
                disabled: this.serverStore.saving,
                onChange: (v: boolean) => {
                  this.serverStore.patch(makePatch("fastWorktreeCheckout", v));
                },
              })
              SettingsToggleRow({
                title: "Beta: Background compaction",
                description: "Compact long thread histories in the background before context limits hit.",
                value: this.serverStore.settings!.backgroundCompactionEnabled,
                disabled: this.serverStore.saving,
                onChange: (v: boolean) => {
                  this.serverStore.patch(makePatch("backgroundCompactionEnabled", v));
                },
              })
              SettingsToggleRow({
                title: "Beta: Workflows",
                description: "Enable multi-step workflow runs on this environment.",
                value: this.serverStore.settings!.workflowsEnabled,
                disabled: this.serverStore.saving,
                showDivider: false,
                onChange: (v: boolean) => {
                  this.serverStore.patch(makePatch("workflowsEnabled", v));
                },
              })
            }

          SettingsSection({
            title: "Beta: Agent feedback"
          }) {
              SettingsChoiceRow({
                title: "Off",
                description: "Agents send no feedback to the T3 team.",
                selected: this.serverStore.settings!.agentFeedbackMode === "off",
                disabled: this.serverStore.saving,
                onSelect: () => {
                  const inner: Record<string, Object> = {};
                  inner["mode"] = "off";
                  this.serverStore.patch(makePatch("agentFeedback", inner));
                },
              })
              SettingsChoiceRow({
                title: "When I ask",
                description: "Preview a short report and send only if you approve.",
                selected: this.serverStore.settings!.agentFeedbackMode === "on-request",
                disabled: this.serverStore.saving,
                onSelect: () => {
                  const inner: Record<string, Object> = {};
                  inner["mode"] = "on-request";
                  this.serverStore.patch(makePatch("agentFeedback", inner));
                },
              })
              SettingsChoiceRow({
                title: "Automatic",
                description: "Agents report T3 Code problems they hit on their own.",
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
        SettingsNote({ text: "Connect an environment to view and restore archived threads." })
      } else {
        Row({ space: 8 }) {
          TextInput({ placeholder: "Search archived threads…", text: this.searchQuery })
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
          Button(this.sortOrder === "newest" ? "Newest" : "Oldest")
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
          title: `Archived Threads (${this.filteredThreads().length})`
        }) {
            if (this.filteredThreads().length === 0) {
              Text(
                this.serverStore.loading
                  ? "Loading archived threads…"
                  : "No archived threads on this environment.",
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

                      Button("Restore")
                        .fontSize(12)
                        .height(30)
                        .borderRadius(10)
                        .backgroundColor(themeStore.p.primary)
                        .fontColor(themeStore.p.primaryForeground)
                        .onClick(() => {
                          this.serverStore.unarchiveThread(t.id);
                        })

                      Button("Delete")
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
                (t: ArchivedThreadView) => t.id,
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
        title: "App",
        footer:
          "T3 Code for HarmonyOS Next, built natively on ArkUI V2. Shares @t3tools/client-runtime with the official clients."
      }) {
          Row() {
            Text("Version").fontSize(15).fontColor(themeStore.p.foreground).layoutWeight(1)
            Text("1.0.0").fontSize(14).fontColor(themeStore.p.muted)
          }
          .width("100%")
          .padding({ left: 14, right: 14, top: 12, bottom: 12 })

          Divider().color(themeStore.p.borderSubtle).margin({ left: 14 })

          Row() {
            Text("Renderer").fontSize(15).fontColor(themeStore.p.foreground).layoutWeight(1)
            Text("ArkUI V2 Native").fontSize(14).fontColor(themeStore.p.muted)
          }
          .width("100%")
          .padding({ left: 14, right: 14, top: 12, bottom: 12 })

          Divider().color(themeStore.p.borderSubtle).margin({ left: 14 })

          Row() {
            Text("Runtime Kernel").fontSize(15).fontColor(themeStore.p.foreground).layoutWeight(1)
            Text("ArkJS + @t3tools/client-runtime").fontSize(13).fontColor(themeStore.p.muted)
          }
          .width("100%")
          .padding({ left: 14, right: 14, top: 12, bottom: 12 })
        }

      if (this.environments.length > 0) {
        SettingsSection({
          title: "Environments"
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
                      : env.phase,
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
            }, (env: EnvironmentSummary) => `${env.environmentId}-${env.phase}`)
          }
      }

      // ---- Client Storage ----
      SettingsSection({
        title: "Client Storage",
        footer:
          "Caches thread lists and server configs locally so screens paint immediately. Clearing cache keeps environments, sign-ins, and settings."
      }) {
          Row({ space: 10 }) {
            Column({ space: 2 }) {
              Text("Local sandbox cache")
                .fontSize(15)
                .fontWeight(FontWeight.Medium)
                .fontColor(themeStore.p.foreground)
              Text(formatByteSize(this.serverStore.cacheSizeBytes))
                .fontSize(13)
                .fontColor(themeStore.p.muted)
            }
            .alignItems(HorizontalAlign.Start)
            .layoutWeight(1)

            Button(this.confirmClearCache ? "Tap again to clear" : "Clear Cache")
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
        title: "Diagnostics"
      }) {
          Column({ space: 10 }) {
            Row({ space: 8 }) {
              Button(this.showDiagnosticsText ? "Hide Report" : "View Diagnostics")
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
              Button("Copy Report")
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
        title: "Licenses & Legal"
      }) {
          Column({ space: 0 }) {
            Row() {
              Text("Open source licenses")
                .fontSize(15)
                .fontColor(themeStore.p.foreground)
                .layoutWeight(1)
              Text(this.showLicenses ? "Hide" : "Show ›")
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
              Text("Legal & Privacy Policy (t3.codes/legal)")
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
