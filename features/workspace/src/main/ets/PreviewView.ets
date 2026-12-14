/**
 * Preview view: lists active server preview sessions (`preview.list`), supports entering a URL, and
 * loads the selected target inside `ArkWeb`.
 */

import { webview } from "@kit.ArkWeb";
import { themeStore, tr, type PreviewSessionView } from "t3runtime";
import type { PreviewTarget } from "./WorkspaceModels.ets";

@ComponentV2
export struct PreviewView {
  @Param sessions: PreviewSessionView[] = [];
  @Param target: PreviewTarget | null = null;
  @Event onSelectTarget: (target: PreviewTarget) => void = (): void => {};

  @Local urlInput: string = "";
  private controller: webview.WebviewController = new webview.WebviewController();

  build() {
    Column() {
      Row({ space: 6 }) {
        TextInput({ placeholder: tr("https://… preview URL", "输入 https://… 预览地址"), text: this.urlInput })
          .layoutWeight(1)
          .fontSize(12)
          .height(34)
          .backgroundColor(themeStore.colors.input ?? themeStore.surface)
          .fontColor(themeStore.text)
          .onChange((value: string) => {
            this.urlInput = value;
          })
        Button(tr("Go", "前往"))
          .fontSize(12)
          .height(34)
          .backgroundColor(themeStore.accent)
          .fontColor("#ffffff")
          .onClick(() => {
            const trimmed = this.urlInput.trim();
            if (trimmed.length > 0) {
              this.onSelectTarget({ kind: "html", url: trimmed, title: trimmed });
            }
          })
      }
      .width("100%")
      .padding(8)

      if (this.sessions.length > 0) {
        Row({ space: 6 }) {
          ForEach(this.sessions, (session: PreviewSessionView) => {
            Button(session.title)
              .fontSize(11)
              .height(26)
              .backgroundColor(themeStore.colors.secondary ?? themeStore.surface)
              .fontColor(themeStore.text)
              .onClick(() => {
                this.onSelectTarget({
                  kind: session.kind === "localhost" ? "localhost" : "html",
                  url: session.url,
                  title: session.title,
                });
              })
          }, (session: PreviewSessionView) => session.id)
        }
        .width("100%")
        .padding({ left: 8, right: 8, bottom: 6 })
      }

      Divider()

      if (this.target !== null && this.target.url.length > 0) {
        Web({ src: this.target.url, controller: this.controller })
          .width("100%")
          .layoutWeight(1)
          .domStorageAccess(true)
          .javaScriptAccess(true)
      } else {
        Column() {
          Text(tr("No preview active", "当前无活动预览"))
            .fontSize(14)
            .fontColor(themeStore.textMuted)
        }
        .layoutWeight(1)
        .justifyContent(FlexAlign.Center)
        .width("100%")
      }
    }
    .width("100%")
    .height("100%")
    .backgroundColor(themeStore.colors.canvas ?? themeStore.surface)
  }
}
