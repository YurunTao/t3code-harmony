/**
 * Message composer: text input, send, and stop-while-running. Attachment picking (Picker Kit) and the
 * `@`/`/` trigger menus are Gate 0 refinements; the send/stop contract here matches the facade.
 */

import { themeStore } from "t3runtime";

@ComponentV2
export struct Composer {
  /** True while the thread has a running turn — swaps Send for Stop. */
  @Param isRunning: boolean = false;
  @Event onSend: (text: string) => void = (): void => {};
  @Event onStop: () => void = (): void => {};

  @Local draft: string = "";

  private submit(): void {
    const text = this.draft.trim();
    if (text.length === 0) {
      return;
    }
    this.onSend(text);
    this.draft = "";
  }

  build() {
    Row({ space: 8 }) {
      TextInput({ placeholder: "Message…", text: this.draft })
        .layoutWeight(1)
        .fontSize(15)
        .backgroundColor(themeStore.colors.input ?? themeStore.surface)
        .fontColor(themeStore.text)
        .placeholderColor(themeStore.textMuted)
        .onChange((value: string) => {
          this.draft = value;
        })
        .onSubmit(() => {
          this.submit();
        })

      if (this.isRunning) {
        Button("Stop")
          .fontSize(14)
          .backgroundColor(themeStore.error)
          .fontColor("#ffffff")
          .onClick(() => {
            this.onStop();
          })
      } else {
        Button("Send")
          .fontSize(14)
          .backgroundColor(themeStore.accent)
          .fontColor(themeStore.colors.accentForeground ?? "#ffffff")
          .onClick(() => {
            this.submit();
          })
      }
    }
    .width("100%")
    .padding(8)
    .alignItems(VerticalAlign.Center)
  }
}
