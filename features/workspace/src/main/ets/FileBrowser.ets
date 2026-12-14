/**
 * File browser: the workspace tree flattened into indented rows (directories first by sort order).
 * Presentational; the entry binds it to WorkspaceStore.fileTree. Selecting a file can open a preview
 * or jump to its diff (Phase 2 wiring).
 */

import { themeStore } from "t3runtime";
import type { FileNode } from "./WorkspaceModels.ets";

interface FlatRow {
  readonly path: string;
  readonly name: string;
  readonly depth: number;
  readonly isDirectory: boolean;
}

function flatten(nodes: FileNode[], depth: number, out: FlatRow[]): FlatRow[] {
  for (const node of nodes) {
    out.push({ path: node.path, name: node.name, depth, isDirectory: node.isDirectory });
    if (node.isDirectory && node.children.length > 0) {
      flatten(node.children, depth + 1, out);
    }
  }
  return out;
}

@ComponentV2
export struct FileBrowser {
  @Param tree: FileNode[] = [];
  @Event onSelect: (path: string) => void = (): void => {};

  build() {
    List({ space: 1 }) {
      ForEach(flatten(this.tree, 0, []), (row: FlatRow) => {
        ListItem() {
          Row({ space: 6 }) {
            Text(row.isDirectory ? "📁" : "📄")
              .fontSize(12)
            Text(row.name)
              .fontSize(13)
              .fontColor(themeStore.text)
              .maxLines(1)
              .textOverflow({ overflow: TextOverflow.Ellipsis })
              .layoutWeight(1)
          }
          .width("100%")
          .padding({ left: 12 + row.depth * 14, top: 6, bottom: 6, right: 8 })
          .onClick(() => {
            this.onSelect(row.path);
          })
        }
      }, (row: FlatRow) => row.path)
    }
    .width("100%")
    .height("100%")
    .backgroundColor(themeStore.colors.sidebar ?? themeStore.surface)
  }
}
