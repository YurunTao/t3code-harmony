/**
 * Native 120Hz ArkUI Markdown renderer matching official T3 Code typography:
 *  - Inline spans via `Text() { ForEach(...) { Span(...) } }`: **bold**, *italic*, `inline code`, [links](url)
 *  - Fenced code blocks with language header, real system clipboard Copy button ("Copy" -> "Copied ✓"), horizontal scroll
 *  - Markdown tables (`| a | b |`) rendered natively with header styling and horizontal scroll
 *  - Headings (# / ## / ### / ####), blockquotes (>), ordered/unordered/task lists, horizontal rules (---)
 *  - Supports `variant: "default" | "userBubble"` so user bubbles keep crisp bubble contrast
 */

import { hapticsManager, preferencesStore, T3RuntimeClient, themeStore, tr } from "t3runtime";
import { T3Icon } from "uikit";
import { RemoteImageCard } from "./RemoteImageCard.ets";

type BlockKind = "code" | "heading" | "quote" | "list" | "table" | "hr" | "image" | "text";
type SpanKind = "plain" | "bold" | "italic" | "code" | "link";

interface InlineSpan {
  readonly kind: SpanKind;
  readonly text: string;
  readonly url: string;
}

interface MdBlock {
  readonly kind: BlockKind;
  readonly content: string;
  readonly meta: string;
  readonly level: number;
  readonly rows: string[][];
}

function parseInlineSpans(source: string): InlineSpan[] {
  const spans: InlineSpan[] = [];
  let i = 0;
  let plain = "";
  const flushPlain = (): void => {
    if (plain.length > 0) {
      spans.push({ kind: "plain", text: plain, url: "" });
      plain = "";
    }
  };

  while (i < source.length) {
    const ch = source[i];

    // Inline code: `...`
    if (ch === "`") {
      const end = source.indexOf("`", i + 1);
      if (end > i + 1) {
        flushPlain();
        spans.push({ kind: "code", text: source.slice(i + 1, end), url: "" });
        i = end + 1;
        continue;
      }
    }

    // Bold: **...**
    if (ch === "*" && i + 1 < source.length && source[i + 1] === "*") {
      const end = source.indexOf("**", i + 2);
      if (end > i + 2) {
        flushPlain();
        spans.push({ kind: "bold", text: source.slice(i + 2, end), url: "" });
        i = end + 2;
        continue;
      }
    }

    // Link: [label](url)
    if (ch === "[") {
      const closeBracket = source.indexOf("]", i + 1);
      if (closeBracket > i + 1 && closeBracket + 1 < source.length && source[closeBracket + 1] === "(") {
        const closeParen = source.indexOf(")", closeBracket + 2);
        if (closeParen > closeBracket + 2) {
          const label = source.slice(i + 1, closeBracket);
          const url = source.slice(closeBracket + 2, closeParen);
          flushPlain();
          spans.push({ kind: "link", text: label, url });
          i = closeParen + 1;
          continue;
        }
      }
    }

    // Italic: *...*
    if (ch === "*" && (i + 1 < source.length && source[i + 1] !== " " && source[i + 1] !== "*")) {
      const end = source.indexOf("*", i + 1);
      if (end > i + 1 && source[end - 1] !== " ") {
        flushPlain();
        spans.push({ kind: "italic", text: source.slice(i + 1, end), url: "" });
        i = end + 1;
        continue;
      }
    }

    plain += ch;
    i += 1;
  }

  flushPlain();
  if (spans.length === 0) {
    spans.push({ kind: "plain", text: source, url: "" });
  }
  return spans;
}

function isTableSeparator(line: string): boolean {
  const trimmed = line.trim();
  if (!trimmed.includes("|")) {
    return false;
  }
  const stripped = trimmed.replace(/\|/g, "").replace(/-/g, "").replace(/:/g, "").replace(/\s/g, "");
  return stripped.length === 0 && trimmed.includes("-");
}

function splitTableRow(line: string): string[] {
  let trimmed = line.trim();
  if (trimmed.startsWith("|")) {
    trimmed = trimmed.slice(1);
  }
  if (trimmed.endsWith("|")) {
    trimmed = trimmed.slice(0, trimmed.length - 1);
  }
  return trimmed.split("|").map((cell: string) => cell.trim());
}

function parseMarkdownBlocks(source: string): MdBlock[] {
  const lines = source.split("\n");
  const blocks: MdBlock[] = [];
  let buffer: string[] = [];
  let inCode = false;
  let lang = "";

  const flushText = (): void => {
    if (buffer.length > 0) {
      blocks.push({ kind: "text", content: buffer.join("\n"), meta: "", level: 0, rows: [] });
      buffer = [];
    }
  };

  for (let i = 0; i < lines.length; i++) {
    const line = lines[i];
    const trimmed = line.trimStart();

    if (trimmed.startsWith("```")) {
      if (inCode) {
        blocks.push({ kind: "code", content: buffer.join("\n"), meta: lang, level: 0, rows: [] });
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

    if (trimmed === "---" || trimmed === "***" || trimmed === "___") {
      flushText();
      blocks.push({ kind: "hr", content: "", meta: "", level: 0, rows: [] });
      continue;
    }

    // Standalone Markdown image: `![alt](url_or_path)`
    if (trimmed.startsWith("![")) {
      const closeBracket = trimmed.indexOf("]", 2);
      if (closeBracket >= 2 && closeBracket + 1 < trimmed.length && trimmed[closeBracket + 1] === "(") {
        const closeParen = trimmed.lastIndexOf(")");
        if (closeParen > closeBracket + 2) {
          const alt = trimmed.slice(2, closeBracket).trim();
          let target = trimmed.slice(closeBracket + 2, closeParen).trim();
          if (target.startsWith("<") && target.endsWith(">")) {
            target = target.slice(1, target.length - 1).trim();
          }
          if (target.length > 0) {
            flushText();
            blocks.push({ kind: "image", content: target, meta: alt, level: 0, rows: [] });
            continue;
          }
        }
      }
    }

    // Markdown table detection: header line with | followed by separator line
    if (trimmed.includes("|") && i + 1 < lines.length && isTableSeparator(lines[i + 1])) {
      flushText();
      const rows: string[][] = [];
      rows.push(splitTableRow(line));
      i += 2; // skip separator
      while (i < lines.length && lines[i].trim().includes("|") && lines[i].trim().length > 0) {
        rows.push(splitTableRow(lines[i]));
        i += 1;
      }
      i -= 1;
      blocks.push({ kind: "table", content: "", meta: "", level: 0, rows });
      continue;
    }

    if (trimmed.startsWith("#### ")) {
      flushText();
      blocks.push({ kind: "heading", content: trimmed.slice(5), meta: "", level: 4, rows: [] });
      continue;
    }
    if (trimmed.startsWith("### ")) {
      flushText();
      blocks.push({ kind: "heading", content: trimmed.slice(4), meta: "", level: 3, rows: [] });
      continue;
    }
    if (trimmed.startsWith("## ")) {
      flushText();
      blocks.push({ kind: "heading", content: trimmed.slice(3), meta: "", level: 2, rows: [] });
      continue;
    }
    if (trimmed.startsWith("# ")) {
      flushText();
      blocks.push({ kind: "heading", content: trimmed.slice(2), meta: "", level: 1, rows: [] });
      continue;
    }
    if (trimmed.startsWith("> ")) {
      flushText();
      blocks.push({ kind: "quote", content: trimmed.slice(2), meta: "", level: 0, rows: [] });
      continue;
    }
    if (trimmed.startsWith("- [x] ") || trimmed.startsWith("- [X] ")) {
      flushText();
      blocks.push({ kind: "list", content: trimmed.slice(6), meta: "☑", level: 0, rows: [] });
      continue;
    }
    if (trimmed.startsWith("- [ ] ")) {
      flushText();
      blocks.push({ kind: "list", content: trimmed.slice(6), meta: "☐", level: 0, rows: [] });
      continue;
    }
    if (trimmed.startsWith("- ") || trimmed.startsWith("* ")) {
      flushText();
      blocks.push({ kind: "list", content: trimmed.slice(2), meta: "•", level: 0, rows: [] });
      continue;
    }

    // Ordered list: "1. foo"
    const dotIdx = trimmed.indexOf(". ");
    if (dotIdx > 0 && dotIdx <= 3) {
      const prefix = trimmed.slice(0, dotIdx);
      let allDigits = true;
      for (let d = 0; d < prefix.length; d++) {
        if (prefix[d] < "0" || prefix[d] > "9") {
          allDigits = false;
          break;
        }
      }
      if (allDigits) {
        flushText();
        blocks.push({ kind: "list", content: trimmed.slice(dotIdx + 2), meta: `${prefix}.`, level: 0, rows: [] });
        continue;
      }
    }

    buffer.push(line);
  }

  if (inCode && buffer.length > 0) {
    blocks.push({ kind: "code", content: buffer.join("\n"), meta: lang, level: 0, rows: [] });
  } else {
    flushText();
  }
  return blocks;
}

const MAX_BLOCK_CACHE = 128;
const MAX_SPAN_CACHE = 256;
const blockCache: Map<string, MdBlock[]> = new Map<string, MdBlock[]>();
const spanCache: Map<string, InlineSpan[]> = new Map<string, InlineSpan[]>();

function cachedParseInlineSpans(source: string): InlineSpan[] {
  if (source.length === 0) {
    return [];
  }
  const hit = spanCache.get(source);
  if (hit !== undefined) {
    spanCache.delete(source);
    spanCache.set(source, hit);
    return hit;
  }
  const parsed = parseInlineSpans(source);
  if (spanCache.size >= MAX_SPAN_CACHE) {
    const oldest = spanCache.keys().next().value as string | undefined;
    if (oldest !== undefined) {
      spanCache.delete(oldest);
    }
  }
  spanCache.set(source, parsed);
  return parsed;
}

function cachedParseMarkdownBlocks(source: string): MdBlock[] {
  if (source.length === 0) {
    return [];
  }
  const hit = blockCache.get(source);
  if (hit !== undefined) {
    blockCache.delete(source);
    blockCache.set(source, hit);
    return hit;
  }
  const parsed = parseMarkdownBlocks(source);
  if (blockCache.size >= MAX_BLOCK_CACHE) {
    const oldest = blockCache.keys().next().value as string | undefined;
    if (oldest !== undefined) {
      blockCache.delete(oldest);
    }
  }
  blockCache.set(source, parsed);
  return parsed;
}

@ComponentV2
export struct MarkdownView {
  @Param text: string = "";
  @Param fontSize: number = 0;
  @Param variant: "default" | "userBubble" = "default";
  @Param environmentId: string = "";
  @Param threadId: string = "";
  @Param cwd: string = "";
  @Event onOpenImage: (url: string, caption: string) => void = (): void => {};

  @Local copiedBlockIndex: number = -1;
  private copyTimerId: number = -1;

  aboutToDisappear(): void {
    if (this.copyTimerId !== -1) {
      clearTimeout(this.copyTimerId);
      this.copyTimerId = -1;
    }
  }

  @Computed
  get blocks(): MdBlock[] {
    return cachedParseMarkdownBlocks(this.text);
  }

  private resolvedFontSize(): number {
    return this.fontSize > 0 ? this.fontSize : themeStore.bodyFontSize;
  }

  private baseTextColor(): string {
    return this.variant === "userBubble" ? themeStore.p.userBubbleForeground : themeStore.p.foreground;
  }

  private codeTextColor(): string {
    return this.variant === "userBubble" ? themeStore.p.userBubbleForeground : themeStore.p.primary;
  }

  private copyCode(code: string, index: number): void {
    hapticsManager.success();
    T3RuntimeClient.shared().copyToClipboard(code).catch(() => undefined);
    this.copiedBlockIndex = index;
    if (this.copyTimerId !== -1) {
      clearTimeout(this.copyTimerId);
    }
    this.copyTimerId = setTimeout(() => {
      this.copyTimerId = -1;
      if (this.copiedBlockIndex === index) {
        this.copiedBlockIndex = -1;
      }
    }, 1400);
  }

  @Builder
  richText(content: string, size: number, color: string) {
    Text() {
      ForEach(cachedParseInlineSpans(content), (span: InlineSpan, idx: number) => {
        if (span.kind === "bold") {
          Span(span.text)
            .fontWeight(FontWeight.Bold)
            .fontColor(color)
        } else if (span.kind === "italic") {
          Span(span.text)
            .fontStyle(FontStyle.Italic)
            .fontColor(color)
        } else if (span.kind === "code") {
          Span(` ${span.text} `)
            .fontFamily("monospace")
            .fontSize(size - 1)
            .fontColor(this.codeTextColor())
        } else if (span.kind === "link") {
          Span(span.text)
            .fontColor(this.variant === "userBubble" ? color : themeStore.p.working)
            .decoration({ type: TextDecorationType.Underline, color: this.variant === "userBubble" ? color : themeStore.p.working })
            .onClick(() => {
              if (span.url.startsWith("http://") || span.url.startsWith("https://")) {
                T3RuntimeClient.shared().openExternalUrl(span.url).catch(() => undefined);
              }
            })
        } else {
          Span(span.text)
            .fontColor(color)
        }
      }, (span: InlineSpan, idx: number) => `${idx}-${span.kind}-${span.text.length}`)
    }
    .fontSize(size)
    .lineHeight(size + 7)
    .copyOption(CopyOptions.LocalDevice)
  }

  build() {
    Column({ space: 7 }) {
      ForEach(this.blocks, (block: MdBlock, index: number) => {
        if (block.kind === "code") {
          Column({ space: 0 }) {
            Row({ space: 8 }) {
              Text(block.meta.length > 0 ? block.meta : tr("code", "代码"))
                .fontSize(11)
                .fontWeight(FontWeight.Medium)
                .fontColor(themeStore.p.muted)
                .layoutWeight(1)
              Row({ space: 4 }) {
                T3Icon({
                  name: this.copiedBlockIndex === index ? "check" : "copy",
                  iconSize: 13,
                  color: this.copiedBlockIndex === index ? themeStore.p.done : themeStore.p.secondary,
                })
                Text(this.copiedBlockIndex === index ? tr("Copied", "已复制") : tr("Copy", "复制"))
                  .fontSize(11)
                  .fontColor(this.copiedBlockIndex === index ? themeStore.p.done : themeStore.p.secondary)
              }
              .height(24)
              .padding({ left: 8, right: 8 })
              .borderRadius(8)
              .backgroundColor(themeStore.p.cardAlt)
              .alignItems(VerticalAlign.Center)
              .onClick(() => {
                this.copyCode(block.content, index);
              })
            }
            .width("100%")
            .padding({ left: 12, right: 8, top: 6, bottom: 6 })
            .border({ width: { bottom: 1 }, color: themeStore.p.borderSubtle })

            if (preferencesStore.codeWordBreak) {
              Text(block.content)
                .fontSize(themeStore.codeFontSize)
                .lineHeight(themeStore.codeFontSize + 6)
                .fontFamily("monospace")
                .fontColor(themeStore.p.codeForeground)
                .copyOption(CopyOptions.LocalDevice)
                .width("100%")
                .padding({ left: 12, right: 12, top: 10, bottom: 10 })
            } else {
              Scroll() {
                Text(block.content)
                  .fontSize(themeStore.codeFontSize)
                  .lineHeight(themeStore.codeFontSize + 6)
                  .fontFamily("monospace")
                  .fontColor(themeStore.p.codeForeground)
                  .copyOption(CopyOptions.LocalDevice)
              }
              .scrollable(ScrollDirection.Horizontal)
              .scrollBar(BarState.Auto)
              .width("100%")
              .padding({ left: 12, right: 12, top: 10, bottom: 10 })
            }
          }
          .alignItems(HorizontalAlign.Start)
          .width("100%")
          .backgroundColor(themeStore.p.codeBackground)
          .borderRadius(12)
          .border({ width: 1, color: themeStore.p.borderSubtle })
        } else if (block.kind === "table") {
          Scroll() {
            Column({ space: 0 }) {
              ForEach(block.rows, (row: string[], rIdx: number) => {
                Row({ space: 0 }) {
                  ForEach(row, (cell: string, cIdx: number) => {
                    Text(cell)
                      .fontSize(this.resolvedFontSize() - 2)
                      .fontWeight(rIdx === 0 ? FontWeight.Bold : FontWeight.Normal)
                      .fontColor(this.baseTextColor())
                      .padding({ left: 10, right: 10, top: 7, bottom: 7 })
                      .constraintSize({ minWidth: 88, maxWidth: 220 })
                  }, (cell: string, cIdx: number) => `${rIdx}-${cIdx}-${cell.length}`)
                }
                .backgroundColor(rIdx === 0 ? themeStore.p.cardAlt : "transparent")
                .border({ width: { bottom: 1 }, color: themeStore.p.borderSubtle })
              }, (_row: string[], rIdx: number) => `tr-${rIdx}`)
            }
            .borderRadius(10)
            .border({ width: 1, color: themeStore.p.borderSubtle })
          }
          .scrollable(ScrollDirection.Horizontal)
          .scrollBar(BarState.Auto)
          .width("100%")
        } else if (block.kind === "hr") {
          Divider()
            .color(themeStore.p.borderSubtle)
            .margin({ top: 4, bottom: 4 })
        } else if (block.kind === "image") {
          RemoteImageCard({
            environmentId: this.environmentId,
            threadId: this.threadId,
            cwd: this.cwd,
            kind: "markdown",
            urlOrPath: block.content,
            caption: block.meta,
            onOpenFullScreen: (url: string, caption: string) => {
              this.onOpenImage(url, caption);
            },
          })
        } else if (block.kind === "heading") {
          Text(block.content)
            .fontSize(
              block.level === 1
                ? this.resolvedFontSize() + 5
                : block.level === 2
                  ? this.resolvedFontSize() + 3
                  : block.level === 3
                    ? this.resolvedFontSize() + 1
                    : this.resolvedFontSize(),
            )
            .fontWeight(FontWeight.Bold)
            .fontColor(this.baseTextColor())
            .width("100%")
            .margin({ top: 6 })
            .copyOption(CopyOptions.LocalDevice)
        } else if (block.kind === "quote") {
          Row({ space: 10 }) {
            Column()
              .width(3)
              .constraintSize({ minHeight: 20 })
              .backgroundColor(themeStore.p.border)
              .borderRadius(2)
            Column() {
              this.richText(
                block.content,
                this.resolvedFontSize() - 1,
                this.variant === "userBubble" ? themeStore.p.userBubbleForeground : themeStore.p.muted,
              )
            }
            .layoutWeight(1)
            .alignItems(HorizontalAlign.Start)
          }
          .width("100%")
          .padding({ left: 6, top: 2, bottom: 2 })
        } else if (block.kind === "list") {
          Row({ space: 8 }) {
            Text(block.meta)
              .fontSize(this.resolvedFontSize())
              .lineHeight(this.resolvedFontSize() + 7)
              .fontColor(this.variant === "userBubble" ? themeStore.p.userBubbleForeground : themeStore.p.muted)
              .constraintSize({ minWidth: 14 })
            Column() {
              this.richText(block.content, this.resolvedFontSize(), this.baseTextColor())
            }
            .layoutWeight(1)
            .alignItems(HorizontalAlign.Start)
          }
          .alignItems(VerticalAlign.Top)
          .width("100%")
          .padding({ left: 4 })
        } else {
          Column() {
            this.richText(block.content, this.resolvedFontSize(), this.baseTextColor())
          }
          .width("100%")
          .alignItems(HorizontalAlign.Start)
        }
      }, (block: MdBlock, index: number) => `${index}-${block.kind}-${block.content.length}-${this.copiedBlockIndex === index ? 1 : 0}`)
    }
    .width("100%")
    .alignItems(HorizontalAlign.Start)
  }
}
