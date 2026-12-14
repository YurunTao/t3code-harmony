/**
 * Official Appearance Settings Screen matching `apps/mobile-nitro/src/features/settings/AppearanceScreen.tsx`:
 *  - Color scheme cards (`System` / `Light` / `Dark`) with live mini-screen previews
 *  - All 6 official OKLCH themes (`T3 Code`, `T3 Chat`, `Grove`, `Ocean`, `Ember`, `Iris`) with
 *    independent Light & Dark swatch selection
 *  - Tool calls in chat (`Show all` / `Hide successful` / `Hide all` / `Zen`)
 *  - Text size stepper (`12–20pt`) + live Text Preview + UI/Monospace font selectors
 *  - Code & Diffs live preview + custom code size (`10–18pt`) + Word break + Diff colors + Diff layout + Ignore whitespace
 *  - Terminal live preview + custom terminal size (`8–20pt`)
 *  - Usage limits bar direction (`Show usage consumed`) + Markdown TeX math rendering
 */

import {
  preferencesStore,
  resolveOhosTheme,
  themeStore,
  type ColorSchemePreference,
  type ThemeOptionView,
} from "t3runtime";
import {
  SettingsChoiceRow,
  SettingsNote,
  SettingsSection,
  SettingsStepperRow,
  SettingsToggleRow,
} from "./SettingsControls.ets";

interface SchemeOption {
  readonly id: ColorSchemePreference;
  readonly label: string;
}

const SCHEMES: SchemeOption[] = [
  { id: "system", label: "System" },
  { id: "light", label: "Light" },
  { id: "dark", label: "Dark" },
];

@ComponentV2
export struct ThemeSettings {
  @Builder
  miniPreviewHalf(themeId: string, mode: "light" | "dark") {
    Column({ space: 3 }) {
      Row({ space: 2 }) {
        Column()
          .width(4)
          .height(4)
          .borderRadius(2)
          .backgroundColor(resolveOhosTheme(themeId, mode).primary)
        Column()
          .layoutWeight(1)
          .height(3)
          .borderRadius(2)
          .backgroundColor(resolveOhosTheme(themeId, mode).muted)
      }
      .width("100%")
      .padding(3)
      .backgroundColor(resolveOhosTheme(themeId, mode).card)

      Column({ space: 3 }) {
        Column()
          .width("76%")
          .height(4)
          .borderRadius(2)
          .backgroundColor(resolveOhosTheme(themeId, mode).border)
        Column()
          .width("50%")
          .height(4)
          .borderRadius(2)
          .backgroundColor(resolveOhosTheme(themeId, mode).border)
      }
      .width("100%")
      .padding({ left: 3, right: 3, top: 4 })
      .alignItems(HorizontalAlign.Start)

      Blank()

      Column()
        .width("74%")
        .height(9)
        .borderRadius(4)
        .backgroundColor(resolveOhosTheme(themeId, mode).userBubble)
        .margin({ right: 3, bottom: 4 })
    }
    .layoutWeight(1)
    .height("100%")
    .backgroundColor(resolveOhosTheme(themeId, mode).screen)
    .alignItems(HorizontalAlign.End)
  }

  build() {
    Column({ space: 18 }) {
      // ---- Color scheme preview cards ----
      Column({ space: 8 }) {
        Text("COLOR SCHEME")
          .fontSize(11)
          .fontWeight(FontWeight.Bold)
          .letterSpacing(0.6)
          .fontColor(themeStore.p.muted)
          .padding({ left: 10 })
          .width("100%")

        Row({ space: 10 }) {
          ForEach(SCHEMES, (scheme: SchemeOption) => {
            Column({ space: 8 }) {
              Row({ space: 0 }) {
                if (scheme.id === "system") {
                  this.miniPreviewHalf(preferencesStore.lightThemeId, "light")
                  this.miniPreviewHalf(preferencesStore.darkThemeId, "dark")
                } else if (scheme.id === "light") {
                  this.miniPreviewHalf(preferencesStore.lightThemeId, "light")
                } else {
                  this.miniPreviewHalf(preferencesStore.darkThemeId, "dark")
                }
              }
              .width(56)
              .height(78)
              .borderRadius(12)
              .border({ width: 1.5, color: themeStore.p.border })
              .clip(true)

              Text(scheme.label)
                .fontSize(14)
                .fontWeight(
                  preferencesStore.themePreference === scheme.id ? FontWeight.Bold : FontWeight.Normal,
                )
                .fontColor(
                  preferencesStore.themePreference === scheme.id
                    ? themeStore.p.foreground
                    : themeStore.p.muted,
                )
            }
            .layoutWeight(1)
            .padding({ top: 10, bottom: 10, left: 6, right: 6 })
            .borderRadius(18)
            .backgroundColor(
              preferencesStore.themePreference === scheme.id
                ? themeStore.p.threadSelected
                : themeStore.p.groupedCard,
            )
            .border({
              width: preferencesStore.themePreference === scheme.id ? 2 : 1,
              color:
                preferencesStore.themePreference === scheme.id
                  ? themeStore.p.primary
                  : themeStore.p.borderSubtle,
            })
            .onClick(() => {
              preferencesStore.setThemePreference(scheme.id);
            })
          }, (scheme: SchemeOption) => `${scheme.id}-${preferencesStore.themePreference === scheme.id ? 1 : 0}-${preferencesStore.lightThemeId}-${preferencesStore.darkThemeId}`)
        }
        .width("100%")
      }
      .width("100%")

      // ---- All 6 Official OKLCH Themes (independent Light / Dark selection!) ----
      SettingsSection({
        title: "Themes (tap ☀ for Light, ☾ for Dark, or row for both)"
      }) {
          ForEach(themeStore.options.slice(), (opt: ThemeOptionView, idx: number) => {
            Column({ space: 0 }) {
              Row({ space: 10 }) {
                // Light swatch button
                Column() {
                  Column()
                    .width(14)
                    .height(14)
                    .borderRadius(7)
                    .backgroundColor(resolveOhosTheme(opt.id, "light").primary)
                }
                .width(34)
                .height(34)
                .borderRadius(17)
                .backgroundColor(resolveOhosTheme(opt.id, "light").screen)
                .border({
                  width: preferencesStore.lightThemeId === opt.id ? 2.5 : 1,
                  color:
                    preferencesStore.lightThemeId === opt.id ? themeStore.p.primary : themeStore.p.border,
                })
                .justifyContent(FlexAlign.Center)
                .alignItems(HorizontalAlign.Center)
                .onClick(() => {
                  preferencesStore.setLightThemeId(opt.id);
                })

                // Dark swatch button
                Column() {
                  Column()
                    .width(14)
                    .height(14)
                    .borderRadius(7)
                    .backgroundColor(resolveOhosTheme(opt.id, "dark").primary)
                }
                .width(34)
                .height(34)
                .borderRadius(17)
                .backgroundColor(resolveOhosTheme(opt.id, "dark").screen)
                .border({
                  width: preferencesStore.darkThemeId === opt.id ? 2.5 : 1,
                  color:
                    preferencesStore.darkThemeId === opt.id ? themeStore.p.primary : themeStore.p.border,
                })
                .justifyContent(FlexAlign.Center)
                .alignItems(HorizontalAlign.Center)
                .onClick(() => {
                  preferencesStore.setDarkThemeId(opt.id);
                })

                Column({ space: 2 }) {
                  Text(opt.label)
                    .fontSize(15)
                    .fontWeight(
                      preferencesStore.lightThemeId === opt.id || preferencesStore.darkThemeId === opt.id
                        ? FontWeight.Bold
                        : FontWeight.Medium,
                    )
                    .fontColor(themeStore.p.foreground)
                  Text(
                    preferencesStore.lightThemeId === opt.id && preferencesStore.darkThemeId === opt.id
                      ? "Light & Dark"
                      : preferencesStore.lightThemeId === opt.id
                        ? "Active for Light"
                        : preferencesStore.darkThemeId === opt.id
                          ? "Active for Dark"
                          : "Tap to apply to both",
                  )
                    .fontSize(11)
                    .fontColor(themeStore.p.muted)
                }
                .alignItems(HorizontalAlign.Start)
                .layoutWeight(1)

                if (preferencesStore.lightThemeId === opt.id || preferencesStore.darkThemeId === opt.id) {
                  Text("✓")
                    .fontSize(15)
                    .fontWeight(FontWeight.Bold)
                    .fontColor(themeStore.p.primary)
                }
              }
              .width("100%")
              .padding({ left: 14, right: 14, top: 10, bottom: 10 })
              .backgroundColor(
                themeStore.themeId === opt.id ? themeStore.p.threadSelected : "transparent",
              )
              .onClick(() => {
                preferencesStore.setBothThemeIds(opt.id);
              })

              if (idx < themeStore.options.length - 1) {
                Divider().color(themeStore.p.borderSubtle).margin({ left: 14 })
              }
            }
          }, (opt: ThemeOptionView) => `${opt.id}-${preferencesStore.lightThemeId}-${preferencesStore.darkThemeId}`)
        }

      // ---- Tool calls in chat ----
      SettingsSection({
        title: "Tool calls in chat",
        footer:
          "Hide commands, edits, and searches agents run. Hide successful keeps failures. Zen shows only final answers. Approvals, questions, and errors always show."
      }) {
          SettingsChoiceRow({
            title: "Show all",
            description: "Display every tool group and thought indicator in the timeline.",
            selected: preferencesStore.toolCallVisibility === "showAll",
            onSelect: () => {
              preferencesStore.toolCallVisibility = "showAll";
              preferencesStore.persist();
            },
          })
          SettingsChoiceRow({
            title: "Hide successful",
            description: "Only show running or failed tool calls; collapse completed steps.",
            selected: preferencesStore.toolCallVisibility === "hideSuccessful",
            onSelect: () => {
              preferencesStore.toolCallVisibility = "hideSuccessful";
              preferencesStore.persist();
            },
          })
          SettingsChoiceRow({
            title: "Hide all",
            description: "Hide all tool call strips while keeping assistant messages and plans.",
            selected: preferencesStore.toolCallVisibility === "hideAll",
            onSelect: () => {
              preferencesStore.toolCallVisibility = "hideAll";
              preferencesStore.persist();
            },
          })
          SettingsChoiceRow({
            title: "Zen",
            description: "Show only user prompts and assistant replies (minimal reading mode).",
            selected: preferencesStore.toolCallVisibility === "zen",
            showDivider: false,
            onSelect: () => {
              preferencesStore.toolCallVisibility = "zen";
              preferencesStore.persist();
            },
          })
        }

      // ---- Text & Typography ----
      SettingsSection({
        title: "Text"
      }) {
          Column({ space: 4 }) {
            Text("Text preview")
              .fontSize(Math.round(preferencesStore.baseFontSize * 1.12))
              .fontWeight(FontWeight.Bold)
              .fontColor(themeStore.p.foreground)
            Text("Chat messages, headings, and prose scale live with this size.")
              .fontSize(preferencesStore.baseFontSize)
              .lineHeight(Math.round(preferencesStore.baseFontSize * 1.44))
              .fontColor(themeStore.p.secondary)
          }
          .width("100%")
          .padding(14)
          .alignItems(HorizontalAlign.Start)
          .backgroundColor(themeStore.p.screen)

          Divider().color(themeStore.p.borderSubtle)

          SettingsStepperRow({
            title: "Text size",
            valueLabel: `${preferencesStore.baseFontSize} pt`,
            canDecrease: preferencesStore.baseFontSize > 12,
            canIncrease: preferencesStore.baseFontSize < 20,
            onDecrease: () => {
              preferencesStore.setBaseFontSize(preferencesStore.baseFontSize - 1);
            },
            onIncrease: () => {
              preferencesStore.setBaseFontSize(preferencesStore.baseFontSize + 1);
            },
          })

          SettingsChoiceRow({
            title: "UI Font · System (HarmonyOS Sans)",
            selected: preferencesStore.uiFontId === "system",
            onSelect: () => {
              preferencesStore.uiFontId = "system";
              preferencesStore.persist();
            },
          })
          SettingsChoiceRow({
            title: "UI Font · DM Sans",
            selected: preferencesStore.uiFontId === "dm-sans",
            onSelect: () => {
              preferencesStore.uiFontId = "dm-sans";
              preferencesStore.persist();
            },
          })
          SettingsChoiceRow({
            title: "Monospace · System Mono",
            selected: preferencesStore.monoFontId === "system",
            onSelect: () => {
              preferencesStore.monoFontId = "system";
              preferencesStore.persist();
            },
          })
          SettingsChoiceRow({
            title: "Monospace · MesloLGS NF (Nerd Font)",
            selected: preferencesStore.monoFontId === "meslo",
            showDivider: false,
            onSelect: () => {
              preferencesStore.monoFontId = "meslo";
              preferencesStore.persist();
            },
          })
        }

      // ---- Code & Diffs ----
      SettingsSection({
        title: "Code & Diffs"
      }) {
          Column() {
            Text("const stream = await client.threads.subscribe({ includeToolCalls: true });")
              .fontSize(themeStore.codeFontSize)
              .lineHeight(Math.round(themeStore.codeFontSize * 1.5))
              .fontFamily("monospace")
              .fontColor(themeStore.p.codeForeground)
              .maxLines(preferencesStore.codeWordBreak ? 4 : 1)
              .textOverflow({ overflow: TextOverflow.Ellipsis })
          }
          .width("100%")
          .padding(12)
          .alignItems(HorizontalAlign.Start)
          .backgroundColor(themeStore.p.codeBackground)

          Divider().color(themeStore.p.borderSubtle)

          SettingsToggleRow({
            title: "Custom code font size",
            value: preferencesStore.customCodeFontSize > 0,
            onChange: (enabled: boolean) => {
              preferencesStore.setCustomCodeFontSize(enabled ? themeStore.codeFontSize : 0);
            },
          })

          if (preferencesStore.customCodeFontSize > 0) {
            SettingsStepperRow({
              title: "Code font size",
              valueLabel: `${preferencesStore.customCodeFontSize} pt`,
              canDecrease: preferencesStore.customCodeFontSize > 10,
              canIncrease: preferencesStore.customCodeFontSize < 18,
              onDecrease: () => {
                preferencesStore.setCustomCodeFontSize(preferencesStore.customCodeFontSize - 1);
              },
              onIncrease: () => {
                preferencesStore.setCustomCodeFontSize(preferencesStore.customCodeFontSize + 1);
              },
            })
          }

          SettingsToggleRow({
            title: "Word break",
            description: "Wrap long code and diff lines instead of scrolling horizontally.",
            value: preferencesStore.codeWordBreak,
            onChange: (v: boolean) => {
              preferencesStore.codeWordBreak = v;
              preferencesStore.persist();
            },
          })

          SettingsChoiceRow({
            title: "Diff colors · Red / Green",
            selected: preferencesStore.diffColorScheme === "red-green",
            onSelect: () => {
              preferencesStore.diffColorScheme = "red-green";
              preferencesStore.persist();
            },
          })
          SettingsChoiceRow({
            title: "Diff colors · Blue / Orange (color-blind friendly)",
            selected: preferencesStore.diffColorScheme === "blue-orange",
            onSelect: () => {
              preferencesStore.diffColorScheme = "blue-orange";
              preferencesStore.persist();
            },
          })
          SettingsToggleRow({
            title: "Ignore whitespace in diffs",
            value: preferencesStore.diffIgnoreWhitespace,
            showDivider: false,
            onChange: (v: boolean) => {
              preferencesStore.diffIgnoreWhitespace = v;
              preferencesStore.persist();
            },
          })
        }

      // ---- Terminal ----
      SettingsSection({
        title: "Terminal"
      }) {
          Column() {
            Text("$ vp run typecheck  ✓ 0 errors in 1.2s")
              .fontSize(themeStore.terminalFontSize)
              .fontFamily("monospace")
              .fontColor("#e4e4e7")
              .maxLines(1)
              .textOverflow({ overflow: TextOverflow.Ellipsis })
          }
          .width("100%")
          .padding(12)
          .alignItems(HorizontalAlign.Start)
          .backgroundColor("#0d1117")

          Divider().color(themeStore.p.borderSubtle)

          SettingsToggleRow({
            title: "Custom terminal font size",
            value: preferencesStore.customTerminalFontSize > 0,
            showDivider: preferencesStore.customTerminalFontSize > 0,
            onChange: (enabled: boolean) => {
              preferencesStore.setCustomTerminalFontSize(enabled ? themeStore.terminalFontSize : 0);
            },
          })

          if (preferencesStore.customTerminalFontSize > 0) {
            SettingsStepperRow({
              title: "Terminal font size",
              valueLabel: `${preferencesStore.customTerminalFontSize} pt`,
              canDecrease: preferencesStore.customTerminalFontSize > 8,
              canIncrease: preferencesStore.customTerminalFontSize < 20,
              showDivider: false,
              onDecrease: () => {
                preferencesStore.setCustomTerminalFontSize(preferencesStore.customTerminalFontSize - 1);
              },
              onIncrease: () => {
                preferencesStore.setCustomTerminalFontSize(preferencesStore.customTerminalFontSize + 1);
              },
            })
          }
        }

      // ---- Usage limits & Markdown ----
      SettingsSection({
        title: "Usage & Markdown"
      }) {
          SettingsToggleRow({
            title: "Show usage consumed",
            description: "Fill usage limit bars from 0% to 100% used instead of draining remaining allowance.",
            value: preferencesStore.usageLimitsShowUsed,
            onChange: (v: boolean) => {
              preferencesStore.usageLimitsShowUsed = v;
              preferencesStore.persist();
            },
          })
          SettingsToggleRow({
            title: "Math rendering (TeX)",
            description: "Highlight inline and block TeX equations in Markdown replies.",
            value: preferencesStore.mathRenderingEnabled,
            showDivider: false,
            onChange: (v: boolean) => {
              preferencesStore.mathRenderingEnabled = v;
              preferencesStore.persist();
            },
          })
        }

      SettingsNote({ text: "All appearance preferences are saved automatically on this device." })
    }
    .width("100%")
  }
}
