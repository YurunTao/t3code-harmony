/**
 * Official-parity Diff Review view:
 *  - Shows horizontal file-picker pills when multiple thread diffs exist (`getFullThreadDiff`)
 *  - Light/dark aware add/delete/hunk highlighting with old/new line numbers
 *  - Inline "Comment to Agent" composer at bottom so you can send targeted diff review feedback directly
 */

import { preferencesStore, themeStore, tr } from "t3runtime";
import type { DiffLine, FileDiff } from "./WorkspaceModels.ets";

function lineColor(kind: string): string {
  const isDark = themeStore.appearance === "dark";
  const blueOrange = preferencesStore.diffColorScheme === "blue-orange";
  if (kind === "added") {
    return blueOrange ? (isDark ? "#79c0ff" : "#0969da") : (isDark ? "#5ee9b5" : "#116329");
  }
  if (kind === "deleted") {
    return blueOrange ? (isDark ? "#ffa657" : "#bc4c00") : (isDark ? "#ff7b72" : "#cf222e");
  }
  if (kind === "hunk") {
    return themeStore.p.working;
  }
  return themeStore.p.codeForeground;
}

function lineBackground(kind: string): string {
  const isDark = themeStore.appearance === "dark";
  const blueOrange = preferencesStore.diffColorScheme === "blue-orange";
  if (kind === "added") {
    return blueOrange ? (isDark ? "#13233b" : "#ddf4ff") : (isDark ? "#122b1d" : "#dafbe1");
  }
  if (kind === "deleted") {
    return blueOrange ? (isDark ? "#332110" : "#fff1e5") : (isDark ? "#31181a" : "#ffebe9");
  }
  if (kind === "hunk") {
    return isDark ? "#1a2538" : "#ddf4ff";
  }
  return themeStore.p.codeBackground;
}

function lineMarker(kind: string): string {
  if (kind === "added") {
    return "+";
  }
  if (kind === "deleted") {
    return "-";
  }
  if (kind === "hunk") {
    return "@";
  }
  return " ";
}

function formatLineNumber(num: number): string {
  return num > 0 ? `${num}` : "";
}

function shortFileName(path: string): string {
  const slash = path.lastIndexOf("/");
  return slash >= 0 ? path.slice(slash + 1) : path;
}

@ComponentV2
export struct DiffReviewView {
  @Param diff: FileDiff | null = null;
  @Param availableDiffs: FileDiff[] = [];
  @Event onSelectDiff: (path: string) => void = (): void => {};
  @Event onCommentToAgent: (comment: string) => void = (): void => {};

  @Local reviewNote: string = "";

  private sendReviewNote(): void {
    const note = this.reviewNote.trim();
    if (note.length === 0 || this.diff === null) {
      return;
    }
    this.onCommentToAgent(`${tr("Regarding", "关于")} \`${this.diff.path}\`: ${note}`);
    this.reviewNote = "";
  }

  build() {
    Column() {
      if (this.availableDiffs.length > 1) {
        Scroll() {
          Row({ space: 6 }) {
            ForEach(this.availableDiffs, (d: FileDiff) => {
              Button(shortFileName(d.path))
                .fontSize(11)
                .height(28)
                .borderRadius(10)
                .backgroundColor(
                  this.diff !== null && this.diff.path === d.path
                    ? themeStore.p.primary
                    : themeStore.p.cardAlt,
                )
                .fontColor(
                  this.diff !== null && this.diff.path === d.path
                    ? themeStore.p.primaryForeground
                    : themeStore.p.foreground,
                )
                .onClick(() => {
                  this.onSelectDiff(d.path);
                })
            }, (d: FileDiff) => `${d.path}-${this.diff !== null && this.diff.path === d.path ? 1 : 0}`)
          }
        }
        .scrollable(ScrollDirection.Horizontal)
        .scrollBar(BarState.Off)
        .width("100%")
        .padding({ left: 10, right: 10, top: 8, bottom: 6 })
        .backgroundColor(themeStore.p.header)
      }

      if (this.diff === null) {
        Column({ space: 8 }) {
          Text(tr("No diff selected", "未选择差异文件"))
            .fontSize(15)
            .fontWeight(FontWeight.Medium)
            .fontColor(themeStore.p.foreground)
          Text(
            tr(
              "Thread diffs appear automatically when the agent edits files, or tap a file in the Git tab.",
              "当智能体修改文件时会自动展示 Diff，或在 Git 页点击文件查看。",
            ),
          )
            .fontSize(12)
            .fontColor(themeStore.p.muted)
            .textAlign(TextAlign.Center)
        }
        .width("100%")
        .layoutWeight(1)
        .justifyContent(FlexAlign.Center)
        .padding(24)
      } else {
        Text(this.diff.path)
          .fontSize(12)
          .fontWeight(FontWeight.Medium)
          .fontColor(themeStore.p.secondary)
          .width("100%")
          .padding({ left: 12, right: 12, top: 8, bottom: 8 })
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
          .backgroundColor(themeStore.p.groupedCard)
        Divider().color(themeStore.p.borderSubtle)

        if (this.diff.lines.length === 0) {
          Column() {
            Text(tr("No textual diff lines (binary file or empty change).", "无文本差异内容（二进制文件或空变更）。"))
              .fontSize(13)
              .fontColor(themeStore.p.muted)
          }
          .width("100%")
          .layoutWeight(1)
          .justifyContent(FlexAlign.Center)
          .padding(20)
        } else {
          List({ space: 0 }) {
            ForEach(this.diff.lines, (line: DiffLine, index: number) => {
              ListItem() {
                Row({ space: 4 }) {
                  Text(formatLineNumber(line.oldNumber))
                    .fontSize(11)
                    .fontFamily("monospace")
                    .fontColor(themeStore.p.tertiary)
                    .width(30)
                    .textAlign(TextAlign.End)
                  Text(formatLineNumber(line.newNumber))
                    .fontSize(11)
                    .fontFamily("monospace")
                    .fontColor(themeStore.p.tertiary)
                    .width(30)
                    .textAlign(TextAlign.End)
                  Text(lineMarker(line.kind))
                    .fontSize(12)
                    .fontFamily("monospace")
                    .fontColor(lineColor(line.kind))
                    .width(12)
                    .textAlign(TextAlign.Center)
                  Text(line.text)
                    .fontSize(themeStore.codeFontSize)
                    .fontFamily("monospace")
                    .fontColor(lineColor(line.kind))
                    .maxLines(preferencesStore.codeWordBreak ? 10 : 1)
                    .copyOption(CopyOptions.LocalDevice)
                    .layoutWeight(1)
                }
                .width("100%")
                .padding({ left: 4, right: 8, top: 2, bottom: 2 })
                .alignItems(VerticalAlign.Top)
                .backgroundColor(lineBackground(line.kind))
              }
            }, (line: DiffLine, index: number) => `${index}:${line.kind}:${line.oldNumber}:${line.newNumber}:${preferencesStore.diffColorScheme}:${preferencesStore.codeWordBreak ? 1 : 0}:${themeStore.appearance}`)
          }
          .layoutWeight(1)
          .width("100%")
          .scrollBar(BarState.Auto)
        }

        // Inline review comment bar
        Row({ space: 8 }) {
          TextInput({ placeholder: tr("Comment on this file to agent…", "针对该文件给智能体留言…"), text: this.reviewNote })
            .layoutWeight(1)
            .height(38)
            .fontSize(13)
            .borderRadius(12)
            .backgroundColor(themeStore.p.inputBackground)
            .fontColor(themeStore.p.foreground)
            .placeholderColor(themeStore.p.placeholder)
            .onChange((v: string) => {
              this.reviewNote = v;
            })
            .onSubmit(() => {
              this.sendReviewNote();
            })
          Button(tr("Send", "发送"))
            .fontSize(12)
            .height(38)
            .borderRadius(12)
            .enabled(this.reviewNote.trim().length > 0)
            .backgroundColor(themeStore.p.primary)
            .fontColor(themeStore.p.primaryForeground)
            .onClick(() => {
              this.sendReviewNote();
            })
        }
        .width("100%")
        .padding({ left: 10, right: 10, top: 8, bottom: 8 })
        .backgroundColor(themeStore.p.groupedCard)
        .border({ width: { top: 1 }, color: themeStore.p.borderSubtle })
      }
    }
    .width("100%")
    .height("100%")
    .backgroundColor(themeStore.p.codeBackground)
  }
}
