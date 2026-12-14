/**
 * File browser: drills into remote workspace folders via `projects.listEntries` and displays file
 * source code via `projects.readFile`.
 */

import { themeStore, tr, type FileContentView } from "t3runtime";
import type { FileNode } from "./WorkspaceModels.ets";

function parentDir(path: string): string {
  const idx = path.lastIndexOf("/");
  return idx > 0 ? path.slice(0, idx) : "";
}

@ComponentV2
export struct FileBrowser {
  @Param tree: FileNode[] = [];
  @Param currentDirectory: string = "";
  @Param fileContent: FileContentView | null = null;
  @Event onOpenDirectory: (dir: string) => void = (): void => {};
  @Event onSelectFile: (path: string) => void = (): void => {};
  @Event onCloseFile: () => void = (): void => {};

  build() {
    Column() {
      if (this.fileContent !== null) {
        Row({ space: 8 }) {
          Button("←")
            .fontSize(12)
            .height(26)
            .backgroundColor(themeStore.colors.secondary ?? themeStore.surface)
            .fontColor(themeStore.text)
            .onClick(() => {
              this.onCloseFile();
            })
          Text(this.fileContent.path)
            .fontSize(12)
            .fontFamily("monospace")
            .fontColor(themeStore.text)
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
            .layoutWeight(1)
        }
        .width("100%")
        .padding({ left: 10, right: 10, top: 8, bottom: 8 })

        Divider()

        Scroll() {
          Text(this.fileContent.content)
            .fontSize(12)
            .fontFamily("monospace")
            .fontColor(themeStore.colors.codeForeground ?? themeStore.text)
            .copyOption(CopyOptions.LocalDevice)
            .padding(10)
            .width("100%")
        }
        .layoutWeight(1)
        .width("100%")
        .backgroundColor(themeStore.colors.codeBackground ?? themeStore.surface)
      } else {
        if (this.currentDirectory.length > 0) {
          Row({ space: 8 }) {
            Button("..")
              .fontSize(12)
              .height(26)
              .backgroundColor(themeStore.colors.secondary ?? themeStore.surface)
              .fontColor(themeStore.text)
              .onClick(() => {
                this.onOpenDirectory(parentDir(this.currentDirectory));
              })
            Text(this.currentDirectory)
              .fontSize(12)
              .fontFamily("monospace")
              .fontColor(themeStore.textMuted)
              .maxLines(1)
              .textOverflow({ overflow: TextOverflow.Ellipsis })
              .layoutWeight(1)
          }
          .width("100%")
          .padding({ left: 10, right: 10, top: 8, bottom: 6 })
          Divider()
        }

        if (this.tree.length === 0) {
          Text(tr("No workspace files loaded", "尚未加载工作区文件"))
            .fontSize(12)
            .fontColor(themeStore.textMuted)
            .padding(12)
            .layoutWeight(1)
        } else {
          List({ space: 1 }) {
            ForEach(this.tree, (node: FileNode) => {
              ListItem() {
                Row({ space: 6 }) {
                  Text(node.isDirectory ? "📁" : "📄").fontSize(12)
                  Text(node.name)
                    .fontSize(13)
                    .fontColor(themeStore.text)
                    .maxLines(1)
                    .textOverflow({ overflow: TextOverflow.Ellipsis })
                    .layoutWeight(1)
                }
                .width("100%")
                .padding({ left: 12, top: 7, bottom: 7, right: 10 })
                .onClick(() => {
                  if (node.isDirectory) {
                    this.onOpenDirectory(node.path);
                  } else {
                    this.onSelectFile(node.path);
                  }
                })
              }
            }, (node: FileNode) => node.path)
          }
          .layoutWeight(1)
          .width("100%")
        }
      }
    }
    .width("100%")
    .height("100%")
    .backgroundColor(themeStore.colors.sidebar ?? themeStore.surface)
  }
}
