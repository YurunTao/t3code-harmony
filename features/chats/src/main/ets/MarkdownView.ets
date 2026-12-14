/**
 * Markdown renderer for thread messages.
 *
 * The plan calls for a native HAST pipeline (shared/markdownPipeline + markdownHast) rendered into
 * ArkUI `Text`/`Span`. This is a structural first pass: it splits the source into fenced code blocks
 * and paragraph/list lines and renders them natively (no WebView), which is the right shape for the
 * 120Hz timeline. Wiring the full HAST tokenizer + inline emphasis/task-list/file-link handling is a
 * Gate 0 refinement — the block-level skeleton and theming here are what matter.
 */

import { themeStore } from "t3runtime";

interface Block {
  readonly kind: "code" | "text";
  readonly content: string;
  readonly lang: string;
}

function splitBlocks(source: string): Block[] {
  const lines = source.split("\n");
  const blocks: Block[] = [];
  let buffer: string[] = [];
  let inCode = false;
  let lang = "";
  const flushText = (): void => {
    if (buffer.length > 0) {
      blocks.push({ kind: "text", content: buffer.join("\n"), lang: "" });
      buffer = [];
    }
  };
  for (const line of lines) {
    const trimmed = line.trimStart();
    if (trimmed.startsWith("```")) {
      if (inCode) {
        blocks.push({ kind: "code", content: buffer.join("\n"), lang });
        buffer = [];
        inCode = false;
        lang = "";
      } else {
        flushText();
        inCode = true;
        lang = trimmed.slice(3).trim();
      }
      continue;
    }
    if (inCode) {
      buffer.push(line);
    } else {
      buffer.push(line);
    }
  }
  if (inCode && buffer.length > 0) {
    blocks.push({ kind: "code", content: buffer.join("\n"), lang });
  } else {
    flushText();
  }
  return blocks;
}

@ComponentV2
export struct MarkdownView {
  @Param text: string = "";
  @Param fontSize: number = 15;

  build() {
    Column({ space: 8 }) {
      ForEach(splitBlocks(this.text), (block: Block, index: number) => {
        if (block.kind === "code") {
          Column() {
            if (block.lang.length > 0) {
              Text(block.lang)
                .fontSize(11)
                .fontColor(themeStore.textMuted)
                .margin({ bottom: 4 })
            }
            Text(block.content)
              .fontSize(13)
              .fontFamily("monospace")
              .fontColor(themeStore.colors.codeForeground ?? themeStore.text)
              .width("100%")
          }
          .alignItems(HorizontalAlign.Start)
          .width("100%")
          .padding(10)
          .backgroundColor(themeStore.colors.codeBackground ?? themeStore.surface)
          .borderRadius(8)
        } else {
          Text(block.content)
            .fontSize(this.fontSize)
            .fontColor(themeStore.text)
            .width("100%")
        }
      }, (block: Block, index: number) => `${index}-${block.kind}`)
    }
    .width("100%")
    .alignItems(HorizontalAlign.Start)
  }
}
