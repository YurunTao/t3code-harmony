/**
 * Appearance settings: system / light / dark. Reads and mutates the `themeStore` singleton directly
 * (its @Trace fields drive re-render), so no props are needed.
 */

import { themeStore } from "t3runtime";

@ComponentV2
export struct ThemeSettings {
  build() {
    Column({ space: 12 }) {
      Text("Appearance")
        .fontSize(16)
        .fontWeight(FontWeight.Bold)
        .fontColor(themeStore.text)
        .width("100%")
        .padding({ left: 16, top: 12, bottom: 4 })

      Row({ space: 8 }) {
        Button("System")
          .fontSize(14)
          .layoutWeight(1)
          .backgroundColor(
            themeStore.preference === "system" ? themeStore.accent : (themeStore.colors.secondary ?? themeStore.surface),
          )
          .fontColor(themeStore.preference === "system" ? "#ffffff" : themeStore.text)
          .onClick(() => {
            themeStore.setPreference("system");
          })
        Button("Light")
          .fontSize(14)
          .layoutWeight(1)
          .backgroundColor(
            themeStore.preference === "light" ? themeStore.accent : (themeStore.colors.secondary ?? themeStore.surface),
          )
          .fontColor(themeStore.preference === "light" ? "#ffffff" : themeStore.text)
          .onClick(() => {
            themeStore.setPreference("light");
          })
        Button("Dark")
          .fontSize(14)
          .layoutWeight(1)
          .backgroundColor(
            themeStore.preference === "dark" ? themeStore.accent : (themeStore.colors.secondary ?? themeStore.surface),
          )
          .fontColor(themeStore.preference === "dark" ? "#ffffff" : themeStore.text)
          .onClick(() => {
            themeStore.setPreference("dark");
          })
      }
      .width("100%")
      .padding({ left: 12, right: 12 })

      Text(`Current appearance: ${themeStore.appearance}`)
        .fontSize(12)
        .fontColor(themeStore.textMuted)
        .width("100%")
        .padding({ left: 16 })
    }
    .width("100%")
  }
}
