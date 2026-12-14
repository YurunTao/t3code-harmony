/**
 * Native 120Hz ArkUI Markdown renderer (zero WebView overhead in scrolling chat timelines).
 * Supports fenced code blocks (with horizontal scroll & language label), headings (#/##/###),
 * blockquotes (>), task/bullet lists, and regular paragraphs.
 */

import { themeStore } from "t3runtime";

type BlockKind = "code" | "heading" | "quote" | "list" | "text";

interface MdBlock {
  readonly kind: BlockKind;
  readonly content: string;
  readonly meta: string;
  readonly level: number;
}

function parseMarkdownBlocks(source: string): MdBlock[] {
  const lines = source.split("\n");
  const blocks: MdBlock[] = [];
  let buffer: string[] = [];
  let inCode = false;
  let lang = "";

  const flushText = (): void => {
    if (buffer.length > 0) {
      blocks.push({ kind: "text", content: buffer.join("\n"), meta: "", level: 0 });
      buffer = [];
    }
  };

  for (let i = 0; i < lines.length; i++) {
    const line = lines[i];
    const trimmed = line.trimStart();

    if (trimmed.startsWith("```")) {
      if (inCode) {
        blocks.push({ kind: "code", content: buffer.join("\n"), meta: lang, level: 0 });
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
      continue;
    }

    if (trimmed.length === 0) {
      flushText();
      continue;
    }

    if (trimmed.startsWith("### ")) {
      flushText();
      blocks.push({ kind: "heading", content: trimmed.slice(4), meta: "", level: 3 });
      continue;
    }
    if (trimmed.startsWith("## ")) {
      flushText();
      blocks.push({ kind: "heading", content: trimmed.slice(3), meta: "", level: 2 });
      continue;
    }
    if (trimmed.startsWith("# ")) {
      flushText();
      blocks.push({ kind: "heading", content: trimmed.slice(2), meta: "", level: 1 });
      continue;
    }
    if (trimmed.startsWith("> ")) {
      flushText();
      blocks.push({ kind: "quote", content: trimmed.slice(2), meta: "", level: 0 });
      continue;
    }
    if (trimmed.startsWith("- [x] ") || trimmed.startsWith("- [X] ")) {
      flushText();
      blocks.push({ kind: "list", content: trimmed.slice(6), meta: "☑", level: 0 });
      continue;
    }
    if (trimmed.startsWith("- [ ] ")) {
      flushText();
      blocks.push({ kind: "list", content: trimmed.slice(6), meta: "☐", level: 0 });
      continue;
    }
    if (trimmed.startsWith("- ") || trimmed.startsWith("* ")) {
      flushText();
      blocks.push({ kind: "list", content: trimmed.slice(2), meta: "•", level: 0 });
      continue;
    }

    buffer.push(line);
  }

  if (inCode && buffer.length > 0) {
    blocks.push({ kind: "code", content: buffer.join("\n"), meta: lang, level: 0 });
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
    Column({ space: 6 }) {
      ForEach(parseMarkdownBlocks(this.text), (block: MdBlock, index: number) => {
        if (block.kind === "code") {
          Column({ space: 4 }) {
            if (block.meta.length > 0) {
              Text(block.meta)
                .fontSize(11)
                .fontColor(themeStore.textMuted)
            }
            Scroll() {
              Text(block.content)
                .fontSize(13)
                .fontFamily("monospace")
                .fontColor(themeStore.colors.codeForeground ?? themeStore.text)
                .copyOption(CopyOptions.LocalDevice)
            }
            .scrollable(ScrollDirection.Horizontal)
            .scrollBar(BarState.Auto)
            .width("100%")
          }
          .alignItems(HorizontalAlign.Start)
          .width("100%")
          .padding(10)
          .backgroundColor(themeStore.colors.codeBackground ?? themeStore.surface)
          .borderRadius(8)
        } else if (block.kind === "heading") {
          Text(block.content)
            .fontSize(block.level === 1 ? this.fontSize + 5 : block.level === 2 ? this.fontSize + 3 : this.fontSize + 1)
            .fontWeight(FontWeight.Bold)
            .fontColor(themeStore.text)
            .width("100%")
            .margin({ top: 4 })
        } else if (block.kind === "quote") {
          Row({ space: 8 }) {
            Column()
              .width(3)
              .height("100%")
              .backgroundColor(themeStore.accent)
              .borderRadius(2)
            Text(block.content)
              .fontSize(this.fontSize - 1)
              .fontColor(themeStore.textMuted)
              .layoutWeight(1)
          }
          .width("100%")
          .padding({ left: 4, top: 2, bottom: 2 })
        } else if (block.kind === "list") {
          Row({ space: 6 }) {
            Text(block.meta)
              .fontSize(this.fontSize)
              .fontColor(themeStore.accent)
            Text(block.content)
              .fontSize(this.fontSize)
              .fontColor(themeStore.text)
              .layoutWeight(1)
              .copyOption(CopyOptions.LocalDevice)
          }
          .alignItems(VerticalAlign.Top)
          .width("100%")
        } else {
          Text(block.content)
            .fontSize(this.fontSize)
            .fontColor(themeStore.text)
            .width("100%")
            .copyOption(CopyOptions.LocalDevice)
        }
      }, (block: MdBlock, index: number) => `${index}-${block.kind}-${block.content.length}`)
    }
    .width("100%")
    .alignItems(HorizontalAlign.Start)
  }
}
