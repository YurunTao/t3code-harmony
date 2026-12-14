/**
 * Terminal view — hosts the Ghostty WASM terminal in an ArkWeb canvas (Phase 3).
 *
 * The `src` points at a bundled rawfile page that loads `libghostty-wasm` and bridges PTY data over a
 * WebMessagePort; a native ArkUI shortcut bar (Esc/Tab/Ctrl/arrows/paste) sits above it. Phase 3 wires
 * the rawfile + the facade's terminal session API; until then this renders the canvas when given a src.
 */

import { webview } from "@kit.ArkWeb";
import { themeStore } from "t3runtime";

@ComponentV2
export struct TerminalView {
  @Param src: string = "";
  private controller: webview.WebviewController = new webview.WebviewController();

  build() {
    Column() {
      if (this.src.length > 0) {
        Web({ src: this.src, controller: this.controller })
          .width("100%")
          .layoutWeight(1)
          .domStorageAccess(true)
          .javaScriptAccess(true)
          .fileAccess(true)
      } else {
        Text("Terminal not connected")
          .fontSize(14)
          .fontColor(themeStore.textMuted)
          .layoutWeight(1)
      }
    }
    .width("100%")
    .height("100%")
    .backgroundColor(themeStore.colors.terminalBackground ?? themeStore.surface)
  }
}
