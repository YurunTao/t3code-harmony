/**
 * Preview view — renders an HTML render / localhost tunnel / MCP-app preview in ArkWeb (Phase 3).
 * The localhost tunnel uses `onInterceptRequest` to proxy through the facade's preview-tunnel API; that
 * wiring is a Phase 3 refinement. For now it renders the target URL when one is set.
 */

import { webview } from "@kit.ArkWeb";
import { themeStore } from "t3runtime";
import type { PreviewTarget } from "./WorkspaceModels.ets";

@ComponentV2
export struct PreviewView {
  @Param target: PreviewTarget | null = null;
  private controller: webview.WebviewController = new webview.WebviewController();

  build() {
    Column() {
      if (this.target !== null && this.target.url.length > 0) {
        Web({ src: this.target.url, controller: this.controller })
          .width("100%")
          .layoutWeight(1)
          .domStorageAccess(true)
          .javaScriptAccess(true)
      } else {
        Text("No preview")
          .fontSize(14)
          .fontColor(themeStore.textMuted)
          .layoutWeight(1)
      }
    }
    .width("100%")
    .height("100%")
    .backgroundColor(themeStore.colors.canvas ?? themeStore.surface)
  }
}
