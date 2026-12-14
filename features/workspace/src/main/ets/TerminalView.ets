/**
 * Remote PTY terminal view: attaches to `terminal.attach` over WebSocket, displays live console
 * output, and provides a native ArkUI keyboard accessory bar (Esc, Tab, Ctrl+C, arrows, Clear) plus
 * a command line input box. Also supports an optional ArkWeb Ghostty canvas URL when provided.
 */

import { webview } from "@kit.ArkWeb";
import { themeStore, tr } from "t3runtime";

@ComponentV2
export struct TerminalView {
  @Param output: string = "";
  @Param connected: boolean = false;
  @Param webSrc: string = "";
  @Event onConnect: () => void = (): void => {};
  @Event onSendInput: (data: string) => void = (): void => {};
  @Event onClear: () => void = (): void => {};

  @Local commandLine: string = "";
  private webController: webview.WebviewController = new webview.WebviewController();

  private submitLine(): void {
    const line = this.commandLine;
    this.onSendInput(`${line}\r`);
    this.commandLine = "";
  }

  build() {
    Column() {
      Row({ space: 6 }) {
        Text(this.connected ? tr("● PTY Connected", "● 终端已连接") : tr("○ PTY Disconnected", "○ 终端未连接"))
          .fontSize(12)
          .fontColor(this.connected ? "#22c55e" : themeStore.textMuted)
          .layoutWeight(1)
        if (!this.connected) {
          Button(tr("Connect", "连接"))
            .fontSize(11)
            .height(26)
            .backgroundColor(themeStore.accent)
            .fontColor("#ffffff")
            .onClick(() => {
              this.onConnect();
            })
        }
        Button(tr("Clear", "清空"))
          .fontSize(11)
          .height(26)
          .backgroundColor(themeStore.colors.secondary ?? themeStore.surface)
          .fontColor(themeStore.text)
          .onClick(() => {
            this.onClear();
          })
      }
      .width("100%")
      .padding({ left: 10, right: 10, top: 8, bottom: 6 })

      Divider()

      if (this.webSrc.length > 0) {
        Web({ src: this.webSrc, controller: this.webController })
          .width("100%")
          .layoutWeight(1)
          .domStorageAccess(true)
          .javaScriptAccess(true)
          .fileAccess(true)
      } else {
        Scroll() {
          Text(
            this.output.length > 0
              ? this.output
              : tr("Tap Connect to attach to the remote workspace shell.", "点击「连接」挂载远程工作区终端。"),
          )
            .fontSize(themeStore.terminalFontSize)
            .fontFamily("monospace")
            .fontColor(themeStore.colors.codeForeground ?? themeStore.text)
            .copyOption(CopyOptions.LocalDevice)
            .padding(10)
            .width("100%")
        }
        .layoutWeight(1)
        .width("100%")
        .align(Alignment.TopStart)
      }

      Divider()

      // Native ArkUI keyboard accessory bar (Esc / Tab / Ctrl+C / Up / Down)
      Row({ space: 6 }) {
        Button("Esc")
          .fontSize(11)
          .height(28)
          .backgroundColor(themeStore.colors.secondary ?? themeStore.surface)
          .fontColor(themeStore.text)
          .onClick(() => {
            this.onSendInput("\u001b");
          })
        Button("Tab")
          .fontSize(11)
          .height(28)
          .backgroundColor(themeStore.colors.secondary ?? themeStore.surface)
          .fontColor(themeStore.text)
          .onClick(() => {
            this.onSendInput("\t");
          })
        Button("Ctrl+C")
          .fontSize(11)
          .height(28)
          .backgroundColor(themeStore.colors.errorSurface ?? themeStore.surface)
          .fontColor(themeStore.error)
          .onClick(() => {
            this.onSendInput("\u0003");
          })
        Button("↑")
          .fontSize(11)
          .height(28)
          .backgroundColor(themeStore.colors.secondary ?? themeStore.surface)
          .fontColor(themeStore.text)
          .onClick(() => {
            this.onSendInput("\u001b[A");
          })
        Button("↓")
          .fontSize(11)
          .height(28)
          .backgroundColor(themeStore.colors.secondary ?? themeStore.surface)
          .fontColor(themeStore.text)
          .onClick(() => {
            this.onSendInput("\u001b[B");
          })
      }
      .width("100%")
      .padding({ left: 8, right: 8, top: 6, bottom: 4 })

      Row({ space: 6 }) {
        TextInput({ placeholder: tr("Command…", "输入命令…"), text: this.commandLine })
          .layoutWeight(1)
          .fontSize(13)
          .fontFamily("monospace")
          .backgroundColor(themeStore.colors.input ?? themeStore.surface)
          .fontColor(themeStore.text)
          .onChange((value: string) => {
            this.commandLine = value;
          })
          .onSubmit(() => {
            this.submitLine();
          })
        Button("↵")
          .fontSize(14)
          .height(36)
          .backgroundColor(themeStore.accent)
          .fontColor("#ffffff")
          .onClick(() => {
            this.submitLine();
          })
      }
      .width("100%")
      .padding({ left: 8, right: 8, top: 4, bottom: 8 })
    }
    .width("100%")
    .height("100%")
    .backgroundColor(themeStore.colors.terminalBackground ?? themeStore.colors.codeBackground ?? themeStore.surface)
  }
}
