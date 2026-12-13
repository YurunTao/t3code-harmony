/**
 * App root — the Phase 1 workspace shell.
 *
 * Wires the reactive stores (EnvironmentStore / ShellStore / ThreadStore) to `WorkspaceShell`:
 *   - sidebar:   paired environments + the selected environment's thread list + pairing form;
 *   - content:   the selected thread's timeline + composer, or a prompt when nothing is selected;
 *   - inspector: reserved for Phase 2+ (diff / git / files).
 *
 * The runtime is started by `EntryAbility`; this page binds the stores to it. Deep ArkUI V2 specifics
 * (@BuilderParam passing, @Trace reactivity, window-size wiring) are Gate 0 refinement items — the
 * store/layout architecture here is what matters and mirrors the plan.
 */

import { WorkspaceShell, breakpointStore } from "uikit";
import {
  EnvironmentStore,
  ShellStore,
  ThreadStore,
  T3RuntimeClient,
  themeStore,
  type EnvironmentSummary,
  type ThreadItem,
  type ThreadRow,
} from "t3runtime";

@Entry
@ComponentV2
struct Index {
  private envStore: EnvironmentStore = new EnvironmentStore();
  private shellStore: ShellStore = new ShellStore();
  private threadStore: ThreadStore = new ThreadStore();

  @Local selectedThreadId: string = "";
  @Local composerText: string = "";
  @Local pairingUrl: string = "";
  @Local statusMessage: string = "";
  @Local isBusy: boolean = false;

  aboutToAppear(): void {
    const runtime = T3RuntimeClient.shared().getRuntime();
    this.envStore.bind(runtime);
    // Gate 0: sync with the real system color mode + initial window width via the window-size listener.
    themeStore.initSystem(false);
    breakpointStore.update(1280);
  }

  aboutToDisappear(): void {
    this.threadStore.unbind();
    this.shellStore.unbind();
    this.envStore.unbind();
  }

  private runtime(): ReturnType<T3RuntimeClient["getRuntime"]> {
    return T3RuntimeClient.shared().getRuntime();
  }

  private selectEnvironment(environmentId: string): void {
    this.envStore.select(environmentId);
    this.threadStore.unbind();
    this.selectedThreadId = "";
    this.shellStore.bind(this.runtime(), environmentId);
  }

  private selectThread(row: ThreadRow): void {
    this.selectedThreadId = row.id;
    this.threadStore.bind(this.runtime(), this.envStore.selectedId, row.id);
  }

  private send(): void {
    if (this.composerText.trim().length === 0) {
      return;
    }
    this.threadStore.send(this.composerText);
    this.composerText = "";
  }

  private pair(): void {
    const url = this.pairingUrl.trim();
    if (url.length === 0) {
      this.statusMessage = "Enter a pairing URL first";
      return;
    }
    this.isBusy = true;
    this.statusMessage = "Pairing…";
    T3RuntimeClient.shared()
      .registerPairing({ pairingUrl: url })
      .then((environmentId: string) => {
        this.statusMessage = `Paired: ${environmentId}`;
        this.pairingUrl = "";
        this.selectEnvironment(environmentId);
      })
      .catch((error: unknown) => {
        this.statusMessage = `Pairing failed: ${error instanceof Error ? error.message : String(error)}`;
      })
      .finally(() => {
        this.isBusy = false;
      });
  }

  @Builder
  sidebar() {
    Column() {
      Text("Environments")
        .fontSize(13)
        .fontColor(this.envStoreSelectedColor())
        .margin({ top: 12, bottom: 4 })

      List({ space: 2 }) {
        ForEach(this.envStore.environments, (env: EnvironmentSummary) => {
          ListItem() {
            Text(env.label.length > 0 ? env.label : env.environmentId)
              .fontSize(15)
              .padding(10)
              .width("100%")
              .onClick(() => {
                this.selectEnvironment(env.environmentId);
              })
          }
        }, (env: EnvironmentSummary) => env.environmentId)
      }
      .height(140)

      Divider()

      Text("Threads")
        .fontSize(13)
        .fontColor(this.envStoreSelectedColor())
        .margin({ top: 8, bottom: 4 })

      List({ space: 2 }) {
        ForEach(this.shellStore.threads, (row: ThreadRow) => {
          ListItem() {
            Column() {
              Text(row.title).fontSize(15).maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
              Text(row.status).fontSize(11).fontColor("#888888")
            }
            .alignItems(HorizontalAlign.Start)
            .width("100%")
            .padding(10)
            .onClick(() => {
              this.selectThread(row);
            })
          }
        }, (row: ThreadRow) => row.id)
      }
      .layoutWeight(1)

      Divider()

      // Pairing form
      TextInput({ placeholder: "Pairing URL (t3 pair)", text: this.pairingUrl })
        .fontSize(13)
        .margin({ left: 8, right: 8 })
        .onChange((value: string) => {
          this.pairingUrl = value;
        })
      Button("Pair")
        .fontSize(14)
        .enabled(!this.isBusy)
        .margin({ top: 6, bottom: 6 })
        .onClick(() => {
          this.pair();
        })
      Text(this.statusMessage)
        .fontSize(11)
        .fontColor("#888888")
        .margin({ bottom: 8 })
        .maxLines(2)
        .textOverflow({ overflow: TextOverflow.Ellipsis })
    }
    .width("100%")
    .height("100%")
  }

  @Builder
  content() {
    Column() {
      if (this.selectedThreadId.length === 0) {
        Column() {
          Text("T3 Code")
            .fontSize(24)
            .fontWeight(FontWeight.Bold)
          Text("Pair an environment, then pick a thread")
            .fontSize(13)
            .fontColor("#888888")
            .margin({ top: 8 })
        }
        .layoutWeight(1)
        .justifyContent(FlexAlign.Center)
      } else {
        List({ space: 10 }) {
          ForEach(this.threadItems(), (item: ThreadItem) => {
            ListItem() {
              Column() {
                Text(this.itemLabel(item.kind))
                  .fontSize(11)
                  .fontColor("#888888")
                Text(item.text)
                  .fontSize(15)
                  .width("100%")
              }
              .alignItems(HorizontalAlign.Start)
              .width("100%")
              .padding(10)
            }
          }, (item: ThreadItem) => item.id)
        }
        .layoutWeight(1)

        Divider()

        Row({ space: 8 }) {
          TextInput({ placeholder: "Message…", text: this.composerText })
            .layoutWeight(1)
            .onChange((value: string) => {
              this.composerText = value;
            })
          Button("Send")
            .onClick(() => {
              this.send();
            })
        }
        .width("100%")
        .padding(8)
      }
    }
    .width("100%")
    .height("100%")
  }

  @Builder
  inspector() {
    Column() {
      Text("Inspector")
        .fontSize(13)
        .fontColor("#888888")
        .margin(12)
      Text("Diff / Git / Files arrive in Phase 2.")
        .fontSize(12)
        .fontColor("#aaaaaa")
        .margin({ left: 12, right: 12 })
    }
    .width("100%")
    .height("100%")
  }

  private threadItems(): ThreadItem[] {
    const thread = this.threadStore.thread;
    return thread === null ? [] : thread.items;
  }

  private itemLabel(kind: ThreadItem["kind"]): string {
    if (kind === "user") {
      return "You";
    }
    if (kind === "assistant") {
      return "Assistant";
    }
    if (kind === "tool") {
      return "Tool";
    }
    if (kind === "plan") {
      return "Plan";
    }
    return kind;
  }

  private envStoreSelectedColor(): string {
    return themeStore.colors.textMuted;
  }

  build() {
    WorkspaceShell({
      sidebar: (): void => {
        this.sidebar();
      },
      content: (): void => {
        this.content();
      },
      inspector: (): void => {
        this.inspector();
      },
    })
  }
}
