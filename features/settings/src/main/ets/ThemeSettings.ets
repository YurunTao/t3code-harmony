/**
 * Official Appearance Settings Screen matching `apps/mobile-nitro/src/features/settings/AppearanceScreen.tsx`:
 *  - Color scheme cards (`System` / `Light` / `Dark`) with live mini-screen previews
 *  - All 6 official OKLCH themes (`T3 Code`, `T3 Chat`, `Grove`, `Ocean`, `Ember`, `Iris`) with
 *    independent Light & Dark swatch selection
 *  - Tool calls in chat (`Show all` / `Hide successful` / `Hide all` / `Zen`)
 *  - Text size stepper (`12–20pt`) + live Text Preview + UI/Monospace font selectors
 *  - Code & Diffs live preview + custom code size (`10–18pt`) + Word break + Diff colors + Ignore whitespace
 *  - Terminal live preview + custom terminal size (`8–20pt`)
 *  - Usage limits bar direction (`Show usage consumed`) + Markdown TeX math rendering
 */

import {
  activeLanguage,
  localizeThemeLabel,
  preferencesStore,
  resolveOhosTheme,
  themeStore,
  tr,
  type ColorSchemePreference,
} from "t3runtime";
import {
  SettingsChoiceRow,
  SettingsNote,
  SettingsSection,
  SettingsStepperRow,
  SettingsToggleRow,
} from "./SettingsControls.ets";

interface ThemeRowState {
  readonly id: string;
  readonly label: string;
  readonly lightSelected: boolean;
  readonly darkSelected: boolean;
  readonly activeCurrent: boolean;
  readonly subtitle: string;
  readonly showDivider: boolean;
}

@ComponentV2
export struct ThemeSettings {
  @Computed
  get themeRows(): ThemeRowState[] {
    const _lang = activeLanguage();
    const lightId = preferencesStore.lightThemeId;
    const darkId = preferencesStore.darkThemeId;
    const currentId = themeStore.themeId;
    const opts = themeStore.options;
    const rows: ThemeRowState[] = [];
    for (let i = 0; i < opts.length; i++) {
      const opt = opts[i];
      const l = lightId === opt.id;
      const d = darkId === opt.id;
      const subtitle =
        l && d
          ? tr("Light & Dark", "浅色与深色均生效")
          : l
            ? tr("Active for Light", "仅浅色模式生效")
            : d
              ? tr("Active for Dark", "仅深色模式生效")
              : tr("Tap to apply to both", "点按同时应用到浅色和深色");
      rows.push({
        id: opt.id,
        label: localizeThemeLabel(opt.id, opt.label),
        lightSelected: l,
        darkSelected: d,
        activeCurrent: currentId === opt.id,
        subtitle,
        showDivider: i < opts.length - 1,
      });
    }
    if (_lang.length < 0) {
      return rows;
    }
    return rows;
  }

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

  @Builder
  schemeCard(schemeId: ColorSchemePreference) {
    Column({ space: 8 }) {
      Row({ space: 0 }) {
        if (schemeId === "system") {
          this.miniPreviewHalf(preferencesStore.lightThemeId, "light")
          this.miniPreviewHalf(preferencesStore.darkThemeId, "dark")
        } else if (schemeId === "light") {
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

      Text(
        schemeId === "system"
          ? tr("System", "跟随系统")
          : schemeId === "light"
            ? tr("Light", "浅色")
            : tr("Dark", "深色"),
      )
        .fontSize(14)
        .fontWeight(
          preferencesStore.themePreference === schemeId ? FontWeight.Bold : FontWeight.Normal,
        )
        .fontColor(
          preferencesStore.themePreference === schemeId
            ? themeStore.p.foreground
            : themeStore.p.muted,
        )
    }
    .layoutWeight(1)
    .padding({ top: 10, bottom: 10, left: 6, right: 6 })
    .borderRadius(18)
    .backgroundColor(
      preferencesStore.themePreference === schemeId
        ? themeStore.p.threadSelected
        : themeStore.p.groupedCard,
    )
    .border({
      width: preferencesStore.themePreference === schemeId ? 2 : 1,
      color:
        preferencesStore.themePreference === schemeId
          ? themeStore.p.primary
          : themeStore.p.borderSubtle,
    })
    .onClick(() => {
      preferencesStore.setThemePreference(schemeId);
    })
  }

  build() {
    Column({ space: 18 }) {
      // ---- Color scheme preview cards (explicit, always reactive) ----
      Column({ space: 8 }) {
        Text(tr("COLOR SCHEME", "外观模式"))
          .fontSize(11)
          .fontWeight(FontWeight.Bold)
          .letterSpacing(0.6)
          .fontColor(themeStore.p.muted)
          .padding({ left: 10 })
          .width("100%")

        Row({ space: 10 }) {
          this.schemeCard("system")
          this.schemeCard("light")
          this.schemeCard("dark")
        }
        .width("100%")
      }
      .width("100%")

      // ---- All 6 Official OKLCH Themes (independent Light / Dark selection!) ----
      SettingsSection({
        title: tr(
          "Themes (tap ☀ for Light, ☾ for Dark, or row for both)",
          "主题配色（点左圆设为浅色，右圆设为深色，点整行同时应用）",
        ),
      }) {
          ForEach(
            this.themeRows,
            (row: ThemeRowState) => {
              Column({ space: 0 }) {
                Row({ space: 10 }) {
                  // Light swatch button
                  Column() {
                    Column()
                      .width(14)
                      .height(14)
                      .borderRadius(7)
                      .backgroundColor(resolveOhosTheme(row.id, "light").primary)
                  }
                  .width(34)
                  .height(34)
                  .borderRadius(17)
                  .backgroundColor(resolveOhosTheme(row.id, "light").screen)
                  .border({
                    width: row.lightSelected ? 2.5 : 1,
                    color: row.lightSelected ? themeStore.p.primary : themeStore.p.border,
                  })
                  .justifyContent(FlexAlign.Center)
                  .alignItems(HorizontalAlign.Center)
                  .onClick(() => {
                    preferencesStore.setLightThemeId(row.id);
                  })

                  // Dark swatch button
                  Column() {
                    Column()
                      .width(14)
                      .height(14)
                      .borderRadius(7)
                      .backgroundColor(resolveOhosTheme(row.id, "dark").primary)
                  }
                  .width(34)
                  .height(34)
                  .borderRadius(17)
                  .backgroundColor(resolveOhosTheme(row.id, "dark").screen)
                  .border({
                    width: row.darkSelected ? 2.5 : 1,
                    color: row.darkSelected ? themeStore.p.primary : themeStore.p.border,
                  })
                  .justifyContent(FlexAlign.Center)
                  .alignItems(HorizontalAlign.Center)
                  .onClick(() => {
                    preferencesStore.setDarkThemeId(row.id);
                  })

                  Column({ space: 2 }) {
                    Text(row.label)
                      .fontSize(15)
                      .fontWeight(
                        row.lightSelected || row.darkSelected ? FontWeight.Bold : FontWeight.Medium,
                      )
                      .fontColor(themeStore.p.foreground)
                    Text(row.subtitle)
                      .fontSize(11)
                      .fontColor(themeStore.p.muted)
                  }
                  .alignItems(HorizontalAlign.Start)
                  .layoutWeight(1)

                  if (row.lightSelected || row.darkSelected) {
                    Text("✓")
                      .fontSize(15)
                      .fontWeight(FontWeight.Bold)
                      .fontColor(themeStore.p.primary)
                  }
                }
                .width("100%")
                .padding({ left: 14, right: 14, top: 10, bottom: 10 })
                .backgroundColor(row.activeCurrent ? themeStore.p.threadSelected : "transparent")
                .onClick(() => {
                  preferencesStore.setBothThemeIds(row.id);
                })

                if (row.showDivider) {
                  Divider().color(themeStore.p.borderSubtle).margin({ left: 14 })
                }
              }
            },
            (row: ThemeRowState) =>
              `${row.id}-${row.lightSelected ? 1 : 0}-${row.darkSelected ? 1 : 0}-${row.activeCurrent ? 1 : 0}-${row.subtitle}`,
          )
        }

      // ---- Tool calls in chat ----
      SettingsSection({
        title: tr("Tool calls in chat", "对话中的工具调用"),
        footer: tr(
          "Hide commands, edits, and searches agents run. Hide successful keeps failures. Zen shows only final answers. Approvals, questions, and errors always show.",
          "控制命令、编辑与搜索步骤的可见性。「隐藏成功步骤」保留失败记录；「极简」仅展示最终回复。审批、提问和错误始终显示。",
        ),
      }) {
          SettingsChoiceRow({
            title: tr("Show all", "全部显示（默认折叠）"),
            description: tr(
              "Display every tool group and thought indicator in the timeline.",
              "在对话时间线中展示紧凑折叠的工具与思考记录。",
            ),
            selected: preferencesStore.toolCallVisibility === "showAll",
            onSelect: () => {
              preferencesStore.toolCallVisibility = "showAll";
              preferencesStore.persist();
            },
          })
          SettingsChoiceRow({
            title: tr("Hide successful", "仅显示运行中与失败"),
            description: tr(
              "Only show running or failed tool calls; hide completed steps.",
              "隐藏已成功完成的工具步骤，仅保留运行中或失败项。",
            ),
            selected: preferencesStore.toolCallVisibility === "hideSuccessful",
            onSelect: () => {
              preferencesStore.toolCallVisibility = "hideSuccessful";
              preferencesStore.persist();
            },
          })
          SettingsChoiceRow({
            title: tr("Hide all", "隐藏全部工具调用"),
            description: tr(
              "Hide all tool call strips while keeping assistant messages and plans.",
              "隐藏全部工具记录，仅保留消息正文与计划卡片。",
            ),
            selected: preferencesStore.toolCallVisibility === "hideAll",
            onSelect: () => {
              preferencesStore.toolCallVisibility = "hideAll";
              preferencesStore.persist();
            },
          })
          SettingsChoiceRow({
            title: tr("Zen", "极简阅读模式 (Zen)"),
            description: tr(
              "Show only user prompts and assistant replies (minimal reading mode).",
              "仅展示用户提问与助手回复，屏蔽所有过程记录。",
            ),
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
        title: tr("Text", "文字与字体"),
      }) {
          Column({ space: 4 }) {
            Text(tr("Text preview", "正文字号预览"))
              .fontSize(Math.round(preferencesStore.baseFontSize * 1.12))
              .fontWeight(FontWeight.Bold)
              .fontColor(themeStore.p.foreground)
            Text(
              tr(
                "Chat messages, headings, and prose scale live with this size.",
                "聊天消息、标题与正文会随当前字号实时缩放。",
              ),
            )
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
            title: tr("Text size", "正文字号"),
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
            title: tr("UI Font · System (HarmonyOS Sans)", "界面字体 · 系统默认 (HarmonyOS Sans)"),
            selected: preferencesStore.uiFontId === "system",
            onSelect: () => {
              preferencesStore.uiFontId = "system";
              preferencesStore.persist();
            },
          })
          SettingsChoiceRow({
            title: tr("UI Font · DM Sans", "界面字体 · DM Sans"),
            selected: preferencesStore.uiFontId === "dm-sans",
            onSelect: () => {
              preferencesStore.uiFontId = "dm-sans";
              preferencesStore.persist();
            },
          })
          SettingsChoiceRow({
            title: tr("Monospace · System Mono", "等宽字体 · 系统等宽"),
            selected: preferencesStore.monoFontId === "system",
            onSelect: () => {
              preferencesStore.monoFontId = "system";
              preferencesStore.persist();
            },
          })
          SettingsChoiceRow({
            title: tr("Monospace · MesloLGS NF (Nerd Font)", "等宽字体 · MesloLGS NF"),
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
        title: tr("Code & Diffs", "代码与差异对比"),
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
            title: tr("Custom code font size", "自定义代码字号"),
            value: preferencesStore.customCodeFontSize > 0,
            onChange: (enabled: boolean) => {
              preferencesStore.setCustomCodeFontSize(enabled ? themeStore.codeFontSize : 0);
            },
          })

          if (preferencesStore.customCodeFontSize > 0) {
            SettingsStepperRow({
              title: tr("Code font size", "代码字号"),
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
            title: tr("Word break", "长代码自动换行"),
            description: tr(
              "Wrap long code and diff lines instead of scrolling horizontally.",
              "自动折行显示长代码和 Diff 行。",
            ),
            value: preferencesStore.codeWordBreak,
            onChange: (v: boolean) => {
              preferencesStore.codeWordBreak = v;
              preferencesStore.persist();
            },
          })

          SettingsChoiceRow({
            title: tr("Diff colors · Red / Green", "Diff 配色 · 红 / 绿"),
            selected: preferencesStore.diffColorScheme === "red-green",
            onSelect: () => {
              preferencesStore.diffColorScheme = "red-green";
              preferencesStore.persist();
            },
          })
          SettingsChoiceRow({
            title: tr(
              "Diff colors · Blue / Orange (color-blind friendly)",
              "Diff 配色 · 蓝 / 橙（色觉友好）",
            ),
            selected: preferencesStore.diffColorScheme === "blue-orange",
            onSelect: () => {
              preferencesStore.diffColorScheme = "blue-orange";
              preferencesStore.persist();
            },
          })
          SettingsToggleRow({
            title: tr("Ignore whitespace in diffs", "Diff 忽略空白变更"),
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
        title: tr("Terminal", "终端"),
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
            title: tr("Custom terminal font size", "自定义终端字号"),
            value: preferencesStore.customTerminalFontSize > 0,
            showDivider: preferencesStore.customTerminalFontSize > 0,
            onChange: (enabled: boolean) => {
              preferencesStore.setCustomTerminalFontSize(enabled ? themeStore.terminalFontSize : 0);
            },
          })

          if (preferencesStore.customTerminalFontSize > 0) {
            SettingsStepperRow({
              title: tr("Terminal font size", "终端字号"),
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
        title: tr("Usage & Markdown", "用量与 Markdown"),
      }) {
          SettingsToggleRow({
            title: tr("Show usage consumed", "用量条显示已用比例"),
            description: tr(
              "Fill usage limit bars from 0% to 100% used instead of draining remaining allowance.",
              "开启后进度条按 0%→100% 展示已用比例；关闭时展示剩余额度。",
            ),
            value: preferencesStore.usageLimitsShowUsed,
            onChange: (v: boolean) => {
              preferencesStore.usageLimitsShowUsed = v;
              preferencesStore.persist();
            },
          })
          SettingsToggleRow({
            title: tr("Math rendering (TeX)", "数学公式渲染 (TeX)"),
            description: tr(
              "Highlight inline and block TeX equations in Markdown replies.",
              "在 Markdown 回复中突出显示行内与块级 TeX 公式。",
            ),
            value: preferencesStore.mathRenderingEnabled,
            showDivider: false,
            onChange: (v: boolean) => {
              preferencesStore.mathRenderingEnabled = v;
              preferencesStore.persist();
            },
          })
        }

      SettingsNote({
        text: tr(
          "All appearance preferences are saved automatically on this device.",
          "所有外观偏好均会自动保存在当前设备上。",
        ),
      })
    }
    .width("100%")
  }
}
