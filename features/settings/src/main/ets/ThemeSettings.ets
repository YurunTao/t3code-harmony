/**
 * Official Appearance settings matching `apps/mobile-nitro`:
 *  - Appearance mode (System / Light / Dark)
 *  - All 6 official T3 Code color themes (T3 Code, T3 Chat, Grove, Ocean, Ember, Iris) with swatch previews
 *  - Message text size scaling (Compact / Default / Large)
 */

import { themeStore, type TextSizePreset, type ThemeOptionView } from "t3runtime";

@ComponentV2
export struct ThemeSettings {
  @Builder
  modeChip(mode: "system" | "light" | "dark", label: string) {
    Button(label)
      .fontSize(13)
      .fontWeight(themeStore.preference === mode ? FontWeight.Bold : FontWeight.Normal)
      .height(36)
      .borderRadius(12)
      .layoutWeight(1)
      .backgroundColor(
        themeStore.preference === mode ? themeStore.p.primary : themeStore.p.cardAlt,
      )
      .fontColor(
        themeStore.preference === mode ? themeStore.p.primaryForeground : themeStore.p.foreground,
      )
      .onClick(() => {
        themeStore.setPreference(mode);
      })
  }

  @Builder
  textSizeChip(preset: TextSizePreset, label: string) {
    Button(label)
      .fontSize(13)
      .fontWeight(themeStore.textSize === preset ? FontWeight.Bold : FontWeight.Normal)
      .height(34)
      .borderRadius(12)
      .layoutWeight(1)
      .backgroundColor(
        themeStore.textSize === preset ? themeStore.p.primary : themeStore.p.cardAlt,
      )
      .fontColor(
        themeStore.textSize === preset ? themeStore.p.primaryForeground : themeStore.p.foreground,
      )
      .onClick(() => {
        themeStore.setTextSize(preset);
      })
  }

  build() {
    Column({ space: 14 }) {
      Text("APPEARANCE")
        .fontSize(11)
        .fontWeight(FontWeight.Bold)
        .fontColor(themeStore.p.muted)
        .width("100%")
        .padding({ left: 4 })

      // Mode card
      Column({ space: 10 }) {
        Row({ space: 8 }) {
          this.modeChip("system", "System")
          this.modeChip("light", "Light")
          this.modeChip("dark", "Dark")
        }
        .width("100%")

        Divider().color(themeStore.p.borderSubtle)

        Text("Color Theme")
          .fontSize(13)
          .fontWeight(FontWeight.Medium)
          .fontColor(themeStore.p.secondary)
          .width("100%")

        // 6 Official T3 Code Themes
        Column({ space: 6 }) {
          ForEach(themeStore.options as ThemeOptionView[], (opt: ThemeOptionView) => {
            Row({ space: 10 }) {
              // Dual swatch dot (bg + accent)
              Stack() {
                Column()
                  .width(26)
                  .height(26)
                  .borderRadius(13)
                  .backgroundColor(
                    themeStore.appearance === "dark" ? opt.previewDarkBg : opt.previewLightBg,
                  )
                  .border({ width: 1, color: themeStore.p.border })
                Column()
                  .width(12)
                  .height(12)
                  .borderRadius(6)
                  .backgroundColor(
                    themeStore.appearance === "dark" ? opt.previewDarkAccent : opt.previewLightAccent,
                  )
              }
              .width(28)
              .height(28)

              Text(opt.label)
                .fontSize(14)
                .fontWeight(themeStore.themeId === opt.id ? FontWeight.Bold : FontWeight.Normal)
                .fontColor(themeStore.p.foreground)
                .layoutWeight(1)

              if (themeStore.themeId === opt.id) {
                Text("✓")
                  .fontSize(15)
                  .fontWeight(FontWeight.Bold)
                  .fontColor(themeStore.p.primary)
              }
            }
            .width("100%")
            .padding({ left: 10, right: 12, top: 8, bottom: 8 })
            .borderRadius(14)
            .backgroundColor(
              themeStore.themeId === opt.id ? themeStore.p.cardAlt : "transparent",
            )
            .onClick(() => {
              themeStore.setThemeId(opt.id);
            })
          }, (opt: ThemeOptionView) => `${opt.id}-${themeStore.themeId}-${themeStore.appearance}`)
        }
        .width("100%")

        Divider().color(themeStore.p.borderSubtle)

        Text("Text Size")
          .fontSize(13)
          .fontWeight(FontWeight.Medium)
          .fontColor(themeStore.p.secondary)
          .width("100%")

        Row({ space: 8 }) {
          this.textSizeChip("compact", "Compact")
          this.textSizeChip("default", "Default")
          this.textSizeChip("large", "Large")
        }
        .width("100%")
      }
      .width("100%")
      .padding(14)
      .borderRadius(20)
      .backgroundColor(themeStore.p.groupedCard)
      .border({ width: 1, color: themeStore.p.borderSubtle })
    }
    .width("100%")
    .padding({ left: 16, right: 16, top: 4, bottom: 16 })
  }
}
