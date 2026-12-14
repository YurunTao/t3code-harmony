/**
 * Diff review: renders one file's unified diff lines with add/delete/hunk coloring,
 * gutter markers, and line numbers. Presentational; bound to WorkspaceStore.selectedDiff.
 */

import { themeStore } from "t3runtime";
import type { DiffLine, FileDiff } from "./WorkspaceModels.ets";

// Diff colors are semantic, not theme-role driven; fixed for visibility across the t3-code palettes.
const ADD_COLOR = "#26a641";
const ADD_BG = "#1a2e1f";
const DEL_COLOR = "#f47174";
const DEL_BG = "#2e1a1c";
const HUNK_BG = "#1e2638";

function lineColor(kind: string): string {
  if (kind === "added") {
    return ADD_COLOR;
  }
  if (kind === "deleted") {
    return DEL_COLOR;
  }
  if (kind === "hunk") {
    return themeStore.accent;
  }
  return themeStore.text;
}

function lineBackground(kind: string): string {
  if (kind === "added") {
    return ADD_BG;
  }
  if (kind === "deleted") {
    return DEL_BG;
  }
  if (kind === "hunk") {
    return HUNK_BG;
  }
  return themeStore.colors.codeBackground ?? themeStore.surface;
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

@ComponentV2
export struct DiffReviewView {
  @Param diff: FileDiff | null = null;

  build() {
    Column() {
      if (this.diff === null) {
        Column({ space: 6 }) {
          Text("No diff selected")
            .fontSize(15)
            .fontColor(themeStore.text)
          Text("Tap a changed file in the Git tab to inspect its line diff.")
            .fontSize(12)
            .fontColor(themeStore.textMuted)
        }
        .width("100%")
        .layoutWeight(1)
        .justifyContent(FlexAlign.Center)
        .padding(24)
      } else {
        Text(this.diff.path)
          .fontSize(13)
          .fontWeight(FontWeight.Medium)
          .fontColor(themeStore.text)
          .width("100%")
          .padding(10)
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
        Divider()

        if (this.diff.lines.length === 0) {
          Column() {
            Text("No textual diff lines (binary file or empty change).")
              .fontSize(13)
              .fontColor(themeStore.textMuted)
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
                    .fontColor(themeStore.textMuted)
                    .width(34)
                    .textAlign(TextAlign.End)
                  Text(formatLineNumber(line.newNumber))
                    .fontSize(11)
                    .fontFamily("monospace")
                    .fontColor(themeStore.textMuted)
                    .width(34)
                    .textAlign(TextAlign.End)
                  Text(lineMarker(line.kind))
                    .fontSize(12)
                    .fontFamily("monospace")
                    .fontColor(lineColor(line.kind))
                    .width(12)
                    .textAlign(TextAlign.Center)
                  Text(line.text)
                    .fontSize(12)
                    .fontFamily("monospace")
                    .fontColor(lineColor(line.kind))
                    .copyOption(CopyOptions.LocalDevice)
                    .layoutWeight(1)
                }
                .width("100%")
                .padding({ left: 4, right: 8, top: 1, bottom: 1 })
                .alignItems(VerticalAlign.Top)
                .backgroundColor(lineBackground(line.kind))
              }
            }, (line: DiffLine, index: number) => `${index}:${line.kind}:${line.oldNumber}:${line.newNumber}`)
          }
          .layoutWeight(1)
          .width("100%")
          .scrollBar(BarState.Auto)
        }
      }
    }
    .width("100%")
    .height("100%")
    .backgroundColor(themeStore.colors.codeBackground ?? themeStore.surface)
  }
}
