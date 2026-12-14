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
  preferencesStore,
  themeStore,
  type NavTabId,
} from "t3runtime";
import {
  SettingsChoiceRow,
  SettingsNote,
  SettingsSection,
  SettingsToggleRow,
} from "./SettingsControls.ets";

interface LangOption {
  readonly code: string;
  readonly label: string;
}

const LANGUAGES: LangOption[] = [
  { code: "system", label: "System default" },
  { code: "en", label: "English" },
  { code: "zh-CN", label: "简体中文" },
  { code: "ja", label: "日本語" },
  { code: "ko", label: "한국어" },
];

interface ShortcutEntry {
  readonly label: string;
  readonly keys: string;
}

const KEYBOARD_SHORTCUTS: ShortcutEntry[] = [
  { label: "Command palette", keys: "⌘K / Ctrl+K" },
  { label: "New thread", keys: "⌘N / Ctrl+N" },
  { label: "Back", keys: "⌘[ / Alt+←" },
  { label: "Jump to thread", keys: "⌘1–9" },
  { label: "Open files", keys: "⇧⌘F" },
  { label: "Open terminal", keys: "⇧⌘T" },
  { label: "Review changes", keys: "⇧⌘R" },
  { label: "Copy PR link or thread", keys: "⇧⌘C" },
  { label: "Next machine", keys: "⇧⌘H" },
];

const SPEECH_LANGUAGES: LangOption[] = [
  { code: "auto", label: "Auto-detect" },
  { code: "en", label: "English" },
  { code: "zh", label: "中文 (Mandarin)" },
  { code: "ja", label: "日本語" },
  { code: "ko", label: "한국어" },
  { code: "es", label: "Español" },
];

function navTabLabel(tab: NavTabId): string {
  if (tab === "chats") return "Chats";
  if (tab === "prs") return "Pull Requests";
  if (tab === "issues") return "Issues";
  return "Usage & Runs";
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
        title: "Agent activity"
      }) {
          SettingsToggleRow({
            title: "Device Notifications",
            description: "Approvals, questions, and finished work from every environment on your account.",
            value: preferencesStore.deviceNotificationsEnabled,
            onChange: (v: boolean) => {
              preferencesStore.deviceNotificationsEnabled = v;
              preferencesStore.persist();
            },
          })
          SettingsToggleRow({
            title: "Only when a thread needs you",
            description: "Approvals, questions, and failures. Finished turns stay quiet.",
            value: preferencesStore.notificationsOnlyWhenNeeded,
            onChange: (v: boolean) => {
              preferencesStore.notificationsOnlyWhenNeeded = v;
              preferencesStore.persist();
            },
          })
          SettingsToggleRow({
            title: "Ongoing Agent Activity",
            description: "Show running agents and pending approvals in an ongoing Live View notification.",
            value: preferencesStore.liveActivitiesEnabled,
            onChange: (v: boolean) => {
              preferencesStore.liveActivitiesEnabled = v;
              preferencesStore.persist();
            },
          })
          SettingsToggleRow({
            title: "In-app banners",
            description: "Show non-intrusive status banners inside T3 Code when another thread finishes.",
            value: preferencesStore.inAppNotificationsEnabled,
            showDivider: false,
            onChange: (v: boolean) => {
              preferencesStore.inAppNotificationsEnabled = v;
              preferencesStore.persist();
            },
          })
        }

      SettingsSection({
        title: "Alert style"
      }) {
          SettingsChoiceRow({
            title: "Off",
            selected: preferencesStore.notificationMode === "off",
            onSelect: () => {
              preferencesStore.notificationMode = "off";
              preferencesStore.persist();
            },
          })
          SettingsChoiceRow({
            title: "Notifications only",
            selected: preferencesStore.notificationMode === "notifications",
            onSelect: () => {
              preferencesStore.notificationMode = "notifications";
              preferencesStore.persist();
            },
          })
          SettingsChoiceRow({
            title: "Sound only",
            selected: preferencesStore.notificationMode === "sound",
            onSelect: () => {
              preferencesStore.notificationMode = "sound";
              preferencesStore.persist();
            },
          })
          SettingsChoiceRow({
            title: "Notifications and sound",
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
            text: "Sign in to T3 Connect so the managed relay can deliver background alerts to this HarmonyOS device.",
          })
          Button("Sign in to T3 Connect")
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
      SettingsSection({
        title: "Language"
      }) {
          ForEach(LANGUAGES, (lang: LangOption, idx: number) => {
            SettingsChoiceRow({
              title: lang.label,
              selected: preferencesStore.language === lang.code,
              showDivider: idx < LANGUAGES.length - 1,
              onSelect: () => {
                preferencesStore.language = lang.code;
                preferencesStore.persist();
              },
            })
          }, (lang: LangOption) => `${lang.code}-${preferencesStore.language === lang.code ? 1 : 0}`)
        }

      SettingsSection({
        title: "Project grouping",
        footer: "Controls how projects across checkouts are grouped in Sidebar and Settings → Projects."
      }) {
          SettingsChoiceRow({
            title: "Group by repository",
            description: "Matching repositories appear as one project.",
            selected: preferencesStore.projectGroupingMode === "repository",
            onSelect: () => {
              preferencesStore.projectGroupingMode = "repository";
              preferencesStore.persist();
            },
          })
          SettingsChoiceRow({
            title: "Group by repository path",
            description: "Keep monorepo paths separate.",
            selected: preferencesStore.projectGroupingMode === "repository_path",
            onSelect: () => {
              preferencesStore.projectGroupingMode = "repository_path";
              preferencesStore.persist();
            },
          })
          SettingsChoiceRow({
            title: "Keep separate",
            description: "Show every workspace as its own project.",
            selected: preferencesStore.projectGroupingMode === "separate",
            showDivider: false,
            onSelect: () => {
              preferencesStore.projectGroupingMode = "separate";
              preferencesStore.persist();
            },
          })
        }

      SettingsSection({
        title: "Sidebar & New threads",
        footer:
          "Fold actively running threads into a dedicated Working section at the top of the thread list."
      }) {
          SettingsToggleRow({
            title: "Working section",
            description: "Keep working and awaiting-input threads pinned in a top Working section.",
            value: preferencesStore.workingShelfEnabled,
            onChange: (v: boolean) => {
              preferencesStore.workingShelfEnabled = v;
              preferencesStore.persist();
            },
          })
          SettingsToggleRow({
            title: "Use last project",
            description: "Start new threads in the last project you used on this device.",
            value: preferencesStore.useLastProjectForNewThreads,
            showDivider: false,
            onChange: (v: boolean) => {
              preferencesStore.useLastProjectForNewThreads = v;
              preferencesStore.persist();
            },
          })
        }

      SettingsSection({
        title: "Timestamp format"
      }) {
          SettingsChoiceRow({
            title: "Locale default",
            selected: preferencesStore.timestampFormat === "locale",
            onSelect: () => {
              preferencesStore.timestampFormat = "locale";
              preferencesStore.persist();
            },
          })
          SettingsChoiceRow({
            title: "12-hour",
            selected: preferencesStore.timestampFormat === "12-hour",
            onSelect: () => {
              preferencesStore.timestampFormat = "12-hour";
              preferencesStore.persist();
            },
          })
          SettingsChoiceRow({
            title: "24-hour",
            selected: preferencesStore.timestampFormat === "24-hour",
            showDivider: false,
            onSelect: () => {
              preferencesStore.timestampFormat = "24-hour";
              preferencesStore.persist();
            },
          })
        }

      SettingsSection({
        title: "Confirmations"
      }) {
          SettingsToggleRow({
            title: "Confirm thread delete",
            value: preferencesStore.confirmThreadDelete,
            onChange: (v: boolean) => {
              preferencesStore.confirmThreadDelete = v;
              preferencesStore.persist();
            },
          })
          SettingsToggleRow({
            title: "Confirm thread archive",
            value: preferencesStore.confirmThreadArchive,
            onChange: (v: boolean) => {
              preferencesStore.confirmThreadArchive = v;
              preferencesStore.persist();
            },
          })
          SettingsToggleRow({
            title: "Confirm terminal close",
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
        title: "Live row preview"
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
                Text("Port Settings Hub to HarmonyOS tablet")
                  .fontSize(preferencesStore.threadRowCompact ? 13 : 15)
                  .fontWeight(FontWeight.Medium)
                  .fontColor(themeStore.p.foreground)
                  .maxLines(preferencesStore.threadRowUniformHeight ? 1 : 2)
                  .textOverflow({ overflow: TextOverflow.Ellipsis })
                  .layoutWeight(1)
                if (preferencesStore.showRowTime) {
                  Text("2m")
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
        title: "Row height & density"
      }) {
          SettingsToggleRow({
            title: "Uniform row height",
            description: "Keep all thread cards the same height by clamping titles to one line.",
            value: preferencesStore.threadRowUniformHeight,
            onChange: (v: boolean) => {
              preferencesStore.threadRowUniformHeight = v;
              preferencesStore.persist();
            },
          })
          SettingsToggleRow({
            title: "Compact density",
            description: "Fit more threads on screen with tighter vertical padding.",
            value: preferencesStore.threadRowCompact,
            showDivider: false,
            onChange: (v: boolean) => {
              preferencesStore.threadRowCompact = v;
              preferencesStore.persist();
            },
          })
        }

      SettingsSection({
        title: "Visible details"
      }) {
          SettingsToggleRow({
            title: "Project monogram",
            value: preferencesStore.showRowMonogram,
            onChange: (v: boolean) => {
              preferencesStore.showRowMonogram = v;
              preferencesStore.persist();
            },
          })
          SettingsToggleRow({
            title: "Git branch / worktree",
            value: preferencesStore.showRowBranch,
            onChange: (v: boolean) => {
              preferencesStore.showRowBranch = v;
              preferencesStore.persist();
            },
          })
          SettingsToggleRow({
            title: "Model / provider",
            value: preferencesStore.showRowModel,
            onChange: (v: boolean) => {
              preferencesStore.showRowModel = v;
              preferencesStore.persist();
            },
          })
          SettingsToggleRow({
            title: "Pull request badge",
            value: preferencesStore.showRowPr,
            onChange: (v: boolean) => {
              preferencesStore.showRowPr = v;
              preferencesStore.persist();
            },
          })
          SettingsToggleRow({
            title: "Relative timestamp",
            value: preferencesStore.showRowTime,
            showDivider: false,
            onChange: (v: boolean) => {
              preferencesStore.showRowTime = v;
              preferencesStore.persist();
            },
          })
        }

      Button("Reset thread rows to default")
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
  build() {
    Column({ space: 16 }) {
      SettingsNote({
        text: "Reorder or hide tabs in the phone bottom bar and tablet header. Settings always stays last. Saved on this device.",
      })

      SettingsSection({
        title: "Tab order"
      }) {
          ForEach(preferencesStore.navigationTabOrder, (tab: NavTabId, index: number) => {
            Column({ space: 0 }) {
              Row({ space: 10 }) {
                Text(navTabIcon(tab))
                  .fontSize(16)
                  .width(26)
                  .textAlign(TextAlign.Center)
                Column({ space: 2 }) {
                  Text(navTabLabel(tab))
                    .fontSize(15)
                    .fontWeight(FontWeight.Medium)
                    .fontColor(
                      preferencesStore.isTabHidden(tab)
                        ? themeStore.p.muted
                        : themeStore.p.foreground,
                    )
                  Text(
                    preferencesStore.isTabHidden(tab)
                      ? "Hidden"
                      : `Visible · Position ${index + 1}`,
                  )
                    .fontSize(11)
                    .fontColor(themeStore.p.muted)
                }
                .alignItems(HorizontalAlign.Start)
                .layoutWeight(1)

                Button(preferencesStore.isTabHidden(tab) ? "Show" : "Hide")
                  .fontSize(12)
                  .height(30)
                  .padding({ left: 10, right: 10, top: 0, bottom: 0 })
                  .borderRadius(10)
                  .backgroundColor(themeStore.p.cardAlt)
                  .fontColor(themeStore.p.foreground)
                  .onClick(() => {
                    preferencesStore.toggleTabHidden(tab);
                  })

                Button("↑")
                  .fontSize(13)
                  .width(30)
                  .height(30)
                  .padding(0)
                  .borderRadius(15)
                  .backgroundColor(themeStore.p.cardAlt)
                  .fontColor(themeStore.p.foreground)
                  .enabled(index > 0)
                  .opacity(index > 0 ? 1 : 0.35)
                  .onClick(() => {
                    preferencesStore.moveTab(tab, -1);
                  })

                Button("↓")
                  .fontSize(13)
                  .width(30)
                  .height(30)
                  .padding(0)
                  .borderRadius(15)
                  .backgroundColor(themeStore.p.cardAlt)
                  .fontColor(themeStore.p.foreground)
                  .enabled(index < preferencesStore.navigationTabOrder.length - 1)
                  .opacity(index < preferencesStore.navigationTabOrder.length - 1 ? 1 : 0.35)
                  .onClick(() => {
                    preferencesStore.moveTab(tab, 1);
                  })
              }
              .width("100%")
              .padding({ left: 14, right: 12, top: 10, bottom: 10 })

              if (index < preferencesStore.navigationTabOrder.length - 1) {
                Divider().color(themeStore.p.borderSubtle).margin({ left: 48 })
              }
            }
          }, (tab: NavTabId, idx: number) => `${tab}-${idx}-${preferencesStore.isTabHidden(tab) ? 1 : 0}`)
        }

      Button("Reset tabs")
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
        title: "While the agent is running"
      }) {
          SettingsChoiceRow({
            title: "Steer",
            description: "Your message reaches the agent right away, steering what it is working on.",
            selected: preferencesStore.followUpBehavior === "steer",
            onSelect: () => {
              preferencesStore.followUpBehavior = "steer";
              preferencesStore.persist();
            },
          })
          SettingsChoiceRow({
            title: "Queue",
            description: "Your message waits in queue and runs after the current turn finishes.",
            selected: preferencesStore.followUpBehavior === "queue",
            showDivider: false,
            onSelect: () => {
              preferencesStore.followUpBehavior = "queue";
              preferencesStore.persist();
            },
          })
        }

      SettingsSection({
        title: "Composer & Reading Width"
      }) {
          SettingsChoiceRow({
            title: "Effort display · Label",
            description: "Show level name (Low / Medium / High) on the composer pill.",
            selected: preferencesStore.effortDisplay === "label",
            onSelect: () => {
              preferencesStore.effortDisplay = "label";
              preferencesStore.persist();
            },
          })
          SettingsChoiceRow({
            title: "Effort display · Bars",
            description: "Show compact rising signal bars (▂▄▆) on the composer pill.",
            selected: preferencesStore.effortDisplay === "bars",
            onSelect: () => {
              preferencesStore.effortDisplay = "bars";
              preferencesStore.persist();
            },
          })
          SettingsChoiceRow({
            title: "Chat width · Comfortable (760vp)",
            selected: preferencesStore.chatWidth === "comfortable",
            onSelect: () => {
              preferencesStore.chatWidth = "comfortable";
              preferencesStore.persist();
            },
          })
          SettingsChoiceRow({
            title: "Chat width · Wide (980vp)",
            selected: preferencesStore.chatWidth === "wide",
            onSelect: () => {
              preferencesStore.chatWidth = "wide";
              preferencesStore.persist();
            },
          })
          SettingsChoiceRow({
            title: "Chat width · Full width",
            selected: preferencesStore.chatWidth === "full",
            onSelect: () => {
              preferencesStore.chatWidth = "full";
              preferencesStore.persist();
            },
          })
          SettingsToggleRow({
            title: "Show skills in / menu",
            value: preferencesStore.showSkillsInSlashMenu,
            showDivider: false,
            onChange: (v: boolean) => {
              preferencesStore.showSkillsInSlashMenu = v;
              preferencesStore.persist();
            },
          })
        }

      SettingsSection({
        title: "Attachments & Feedback"
      }) {
          SettingsToggleRow({
            title: "Resize image attachments",
            description:
              "Scale attached images to at most 2000px on the longest edge so providers accept long threads.",
            value: preferencesStore.resizeImageAttachments,
            onChange: (v: boolean) => {
              preferencesStore.resizeImageAttachments = v;
              preferencesStore.persist();
            },
          })
          SettingsToggleRow({
            title: "Streaming haptics",
            description: "Subtle tactile feedback while replies stream in.",
            value: preferencesStore.streamingHapticsEnabled,
            showDivider: false,
            onChange: (v: boolean) => {
              preferencesStore.streamingHapticsEnabled = v;
              preferencesStore.persist();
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
        title: "Return key (hardware keyboard)",
        footer: "Applies to the composer when using an external keyboard on tablet or 2-in-1."
      }) {
          SettingsChoiceRow({
            title: "Send message",
            description: "Enter sends the message immediately.",
            selected: preferencesStore.composerEnterBehavior === "send",
            onSelect: () => {
              preferencesStore.composerEnterBehavior = "send";
              preferencesStore.persist();
            },
          })
          SettingsChoiceRow({
            title: "Insert new line",
            description: "Enter inserts a new line; tap the send button to dispatch.",
            selected: preferencesStore.composerEnterBehavior === "newline",
            showDivider: false,
            onSelect: () => {
              preferencesStore.composerEnterBehavior = "newline";
              preferencesStore.persist();
            },
          })
        }

      SettingsSection({
        title: "Shortcuts reference"
      }) {
          ForEach(KEYBOARD_SHORTCUTS, (sc: ShortcutEntry, idx: number) => {
            Column({ space: 0 }) {
              Row() {
                Text(sc.label)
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
          }, (sc: ShortcutEntry) => sc.label)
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
      SettingsSection({
        title: "Transcription language"
      }) {
          ForEach(SPEECH_LANGUAGES, (lang: LangOption, idx: number) => {
            SettingsChoiceRow({
              title: lang.label,
              selected: preferencesStore.speechLanguage === lang.code,
              showDivider: idx < SPEECH_LANGUAGES.length - 1,
              onSelect: () => {
                preferencesStore.speechLanguage = lang.code;
                preferencesStore.persist();
              },
            })
          }, (lang: LangOption) => `${lang.code}-${preferencesStore.speechLanguage === lang.code ? 1 : 0}`)
        }

      SettingsSection({
        title: "Dictation processing"
      }) {
          SettingsToggleRow({
            title: "Streaming transcription",
            description: "Show words as you speak instead of waiting until recording stops.",
            value: preferencesStore.speechStreaming,
            onChange: (v: boolean) => {
              preferencesStore.speechStreaming = v;
              preferencesStore.persist();
            },
          })
          SettingsToggleRow({
            title: "Silence filtering",
            description: "Automatically trim leading and trailing silence before transcription.",
            value: preferencesStore.speechSilenceFiltering,
            onChange: (v: boolean) => {
              preferencesStore.speechSilenceFiltering = v;
              preferencesStore.persist();
            },
          })
          SettingsToggleRow({
            title: "Remove filler words",
            description: "Clean up spoken fillers (um, uh, like) from dictated prompts.",
            value: preferencesStore.speechRemoveFillerWords,
            onChange: (v: boolean) => {
              preferencesStore.speechRemoveFillerWords = v;
              preferencesStore.persist();
            },
          })
          SettingsToggleRow({
            title: "Translate speech to English",
            value: preferencesStore.speechTranslateToEnglish,
            showDivider: false,
            onChange: (v: boolean) => {
              preferencesStore.speechTranslateToEnglish = v;
              preferencesStore.persist();
            },
          })
        }

      SettingsSection({
        title: "Read aloud"
      }) {
          SettingsChoiceRow({
            title: "Off",
            selected: preferencesStore.readAloudMode === "off",
            onSelect: () => {
              preferencesStore.readAloudMode = "off";
              preferencesStore.persist();
            },
          })
          SettingsChoiceRow({
            title: "Manual",
            description: "Show a speak action on assistant messages.",
            selected: preferencesStore.readAloudMode === "manual",
            onSelect: () => {
              preferencesStore.readAloudMode = "manual";
              preferencesStore.persist();
            },
          })
          SettingsChoiceRow({
            title: "Auto",
            description: "Read completed answers aloud automatically.",
            selected: preferencesStore.readAloudMode === "auto",
            showDivider: false,
            onSelect: () => {
              preferencesStore.readAloudMode = "auto";
              preferencesStore.persist();
            },
          })
        }

      SettingsSection({
        title: "Custom vocabulary",
        footer: "Comma-separated project names, symbols, or technical terms to bias transcription."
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
            Button("Save vocabulary")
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
