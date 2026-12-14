/**
 * Diff review: renders one file's diff lines with add/delete coloring and line numbers. Presentational;
 * the entry binds it to WorkspaceStore.selectedDiff. Inline review comments (send-to-agent) are a
 * Phase 2 refinement layered on the facade.
 */

import { themeStore } from "t3runtime";
import type { DiffLine, FileDiff } from "./WorkspaceModels.ets";

// Diff colors are semantic, not theme-role driven; fixed for visibility across the t3-code palettes.
const ADD_COLOR = "#26a641";
const ADD_BG = "#1a2e1f";
const DEL_COLOR = "#f47174";
const DEL_BG = "#2e1a1c";

function lineColor(kind: string): string {
  if (kind === "added") {
    return ADD_COLOR;
  }
  if (kind === "deleted") {
    return DEL_COLOR;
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
  return themeStore.colors.codeBackground ?? themeStore.surface;
}

@ComponentV2
export struct DiffReviewView {
  @Param diff: FileDiff | null = null;

  build() {
    Column() {
      if (this.diff === null) {
        Column() {
          Text("No file selected")
            .fontSize(15)
            .fontColor(themeStore.textMuted)
        }
        .layoutWeight(1)
        .justifyContent(FlexAlign.Center)
      } else {
        Text(this.diff.path)
          .fontSize(13)
          .fontColor(themeStore.text)
          .width("100%")
          .padding(10)

        List({ space: 0 }) {
          ForEach(this.diff.lines, (line: DiffLine, index: number) => {
            ListItem() {
              Row() {
                Text(`${line.oldNumber}`)
                  .fontSize(11)
                  .fontColor(themeStore.textMuted)
                  .width(40)
                  .textAlign(TextAlign.End)
                Text(`${line.newNumber}`)
                  .fontSize(11)
                  .fontColor(themeStore.textMuted)
                  .width(40)
                  .textAlign(TextAlign.End)
                Text(line.text)
                  .fontSize(12)
                  .fontFamily("monospace")
                  .fontColor(lineColor(line.kind))
                  .layoutWeight(1)
              }
              .width("100%")
              .backgroundColor(lineBackground(line.kind))
            }
          }, (line: DiffLine, index: number) => `${index}`)
        }
        .layoutWeight(1)
        .scrollBar(BarState.Auto)
      }
    }
    .width("100%")
    .height("100%")
    .backgroundColor(themeStore.colors.codeBackground ?? themeStore.surface)
  }
}
