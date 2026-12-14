/**
 * App root — integrates the feature HARs into the workspace shell.
 *
 *   - sidebar:   chats `SessionList` (environments + threads + new-chat).
 *   - content:   `PairingScreen` when nothing is paired, else a prompt, else chats
 *                `ThreadTimeline` + `Composer`.
 *   - inspector: workspace `GitPanel` (Phase 2 data wiring is a documented facade extension).
 *   - settings / forge / new-chat: full-screen conditional pages (simpler and safer than
 *     bindSheet for a scaffold; swap to bindSheet once verified on device).
 *
 * Window-width → breakpoint and color-mode → theme wiring live in `EntryAbility`, not here. The
 * runtime is started there too; this page only binds the stores to it.
 */

import { WorkspaceShell } from "uikit";
import {
  EnvironmentStore,
  ShellStore,
  ThreadStore,
  T3Runtime,
  T3RuntimeClient,
  themeStore,
  type EnvironmentSummary,
  type ProjectRow,
  type ThreadRow,
} from "t3runtime";
import { Composer, NewChatSheet, SessionList, ThreadTimeline } from "chats";
import { EnvironmentList, PairingScreen, ThemeSettings } from "settings";
import { ForgeStore, PullRequestList, UsageDashboard } from "forge";
import { GitPanel, WorkspaceStore } from "workspace";

@Entry
@ComponentV2
struct Index {
  private envStore: EnvironmentStore = new EnvironmentStore();
  private shellStore: ShellStore = new ShellStore();
  private threadStore: ThreadStore = new ThreadStore();
  private workspaceStore: WorkspaceStore = new WorkspaceStore();
  private forgeStore: ForgeStore = new ForgeStore();

  @Local selectedThreadId: string = "";
  @Local showSettings: boolean = false;
  @Local showForge: boolean = false;
  @Local showNewChat: boolean = false;
  @Local isBusy: boolean = false;
  @Local statusMessage: string = "";

  aboutToAppear(): void {
    this.envStore.bind(this.runtime());
  }

  aboutToDisappear(): void {
    this.threadStore.unbind();
    this.shellStore.unbind();
    this.workspaceStore.unbind();
    this.forgeStore.unbind();
    this.envStore.unbind();
  }

  private runtime(): T3Runtime {
    return T3RuntimeClient.shared().getRuntime();
  }

  private selectEnvironment(environmentId: string): void {
    this.envStore.select(environmentId);
    this.threadStore.unbind();
    this.selectedThreadId = "";
    this.shellStore.bind(this.runtime(), environmentId);
    this.workspaceStore.bind(this.runtime(), environmentId, "");
    this.forgeStore.bind(this.runtime(), environmentId);
  }

  private selectThread(row: ThreadRow): void {
    this.selectedThreadId = row.id;
    this.threadStore.bind(this.runtime(), this.envStore.selectedId, row.id);
    this.workspaceStore.bind(this.runtime(), this.envStore.selectedId, row.id);
  }

  private send(text: string): void {
    this.threadStore.send(text);
  }

  private stop(): void {
    this.threadStore.stop();
  }

  private pair(url: string): void {
    this.isBusy = true;
    this.statusMessage = "Pairing…";
    T3RuntimeClient.shared()
      .registerPairing({ pairingUrl: url })
      .then((environmentId: string) => {
        this.statusMessage = `Paired: ${environmentId}`;
        this.selectEnvironment(environmentId);
      })
      .catch((error: Error) => {
        this.statusMessage = `Pairing failed: ${error instanceof Error ? error.message : String(error)}`;
      })
      .finally(() => {
        this.isBusy = false;
      });
  }

  private createThread(projectId: string): void {
    this.showNewChat = false;
    // Fire-and-forget; the shell watch refreshes the thread list. Facade returns void.
    this.runtime()
      .createThread(this.envStore.selectedId, { projectId })
      .catch((error: Error) => {
        this.statusMessage = `New chat failed: ${error instanceof Error ? error.message : String(error)}`;
      });
  }

  private removeEnvironment(environmentId: string): void {
    this.envStore.remove(environmentId);
  }

  private retryEnvironment(environmentId: string): void {
    this.runtime().retryEnvironment(environmentId).catch(() => undefined);
  }

  private projects(): ProjectRow[] {
    return this.shellStore.projects;
  }

  @Builder
  topBar() {
    Row({ space: 8 }) {
      Text("T3 Code")
        .fontSize(18)
        .fontWeight(FontWeight.Bold)
        .fontColor(themeStore.text)
        .layoutWeight(1)
      Button("New")
        .fontSize(13)
        .backgroundColor(themeStore.colors.secondary ?? themeStore.surface)
        .fontColor(themeStore.text)
        .onClick(() => {
          this.showNewChat = true;
        })
      Button("Forge")
        .fontSize(13)
        .backgroundColor(themeStore.colors.secondary ?? themeStore.surface)
        .fontColor(themeStore.text)
        .onClick(() => {
          this.showForge = true;
        })
      Button("Settings")
        .fontSize(13)
        .backgroundColor(themeStore.colors.secondary ?? themeStore.surface)
        .fontColor(themeStore.text)
        .onClick(() => {
          this.showSettings = true;
        })
    }
    .width("100%")
    .padding({ left: 16, right: 12, top: 10, bottom: 10 })
  }

  @Builder
  pageHeader(title: string) {
    Row() {
      Text(title)
        .fontSize(18)
        .fontWeight(FontWeight.Bold)
        .fontColor(themeStore.text)
        .layoutWeight(1)
      Button("Close")
        .fontSize(13)
        .backgroundColor(themeStore.colors.secondary ?? themeStore.surface)
        .fontColor(themeStore.text)
        .onClick(() => {
          this.showSettings = false;
          this.showForge = false;
          this.showNewChat = false;
        })
    }
    .width("100%")
    .padding({ left: 16, right: 12, top: 10, bottom: 10 })
  }

  @Builder
  sidebar() {
    SessionList({
      environments: this.envStore.environments,
      threads: this.shellStore.threads,
      selectedEnvironmentId: this.envStore.selectedId,
      selectedThreadId: this.selectedThreadId,
      onSelectEnvironment: (id: string) => {
        this.selectEnvironment(id);
      },
      onSelectThread: (row: ThreadRow) => {
        this.selectThread(row);
      },
      onNewChat: () => {
        this.showNewChat = true;
      },
    })
  }

  @Builder
  content() {
    if (this.envStore.environments.length === 0) {
      PairingScreen({
        onPair: (url: string) => {
          this.pair(url);
        },
      })
    } else if (this.selectedThreadId.length === 0) {
      Column() {
        Text("Select a thread")
          .fontSize(16)
          .fontColor(themeStore.textMuted)
        if (this.statusMessage.length > 0) {
          Text(this.statusMessage)
            .fontSize(12)
            .fontColor(themeStore.textMuted)
            .margin({ top: 8 })
        }
      }
      .layoutWeight(1)
      .justifyContent(FlexAlign.Center)
      .width("100%")
    } else {
      Column() {
        ThreadTimeline({
          items: this.threadStore.thread === null ? [] : this.threadStore.thread.items,
          onRespond: (item, decision) => {
            // Phase 1: approval responses need the request id from the snapshot item, which the
            // current ThreadItem model does not carry yet — a documented facade/model extension.
            // runtime.respondToApproval(envId, { threadId, requestId, decision });
          },
        })
        Divider()
        Composer({
          isRunning: false,
          onSend: (text: string) => {
            this.send(text);
          },
          onStop: () => {
            this.stop();
          },
        })
      }
      .layoutWeight(1)
      .width("100%")
    }
  }

  @Builder
  inspector() {
    GitPanel({
      gitStatus: this.workspaceStore.gitStatus,
      commits: this.workspaceStore.commits,
      onSelectFile: (path: string) => {
        // Phase 2: open the file's diff via the facade once workspace diff APIs exist.
      },
    })
  }

  @Builder
  settingsPage() {
    Column() {
      this.pageHeader("Settings")
      Scroll() {
        Column({ space: 16 }) {
          ThemeSettings()
          Divider()
          EnvironmentList({
            environments: this.envStore.environments,
            selectedId: this.envStore.selectedId,
            onSelect: (id: string) => {
              this.selectEnvironment(id);
              this.showSettings = false;
            },
            onRemove: (id: string) => {
              this.removeEnvironment(id);
            },
            onRetry: (id: string) => {
              this.retryEnvironment(id);
            },
          })
        }
        .width("100%")
      }
      .layoutWeight(1)
      .width("100%")
    }
    .width("100%")
    .height("100%")
    .backgroundColor(themeStore.colors.canvas ?? themeStore.surface)
  }

  @Builder
  forgePage() {
    Column() {
      this.pageHeader("Forge")
      PullRequestList({
        pullRequests: this.forgeStore.pullRequests,
        onSelect: (id: string) => {
          // Phase 4: open PR detail (checks, review) via the facade.
        },
      })
      Divider()
      UsageDashboard({ usage: this.forgeStore.usage })
    }
    .width("100%")
    .height("100%")
    .backgroundColor(themeStore.colors.canvas ?? themeStore.surface)
  }

  @Builder
  newChatPage() {
    Column() {
      this.pageHeader("New Chat")
      NewChatSheet({
        projects: this.projects(),
        onCreate: (projectId: string) => {
          this.createThread(projectId);
        },
        onDismiss: () => {
          this.showNewChat = false;
        },
      })
    }
    .width("100%")
    .height("100%")
    .backgroundColor(themeStore.colors.canvas ?? themeStore.surface)
  }

  build() {
    if (this.showSettings) {
      this.settingsPage()
    } else if (this.showForge) {
      this.forgePage()
    } else if (this.showNewChat) {
      this.newChatPage()
    } else {
      Column() {
        this.topBar()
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
      .width("100%")
      .height("100%")
      .backgroundColor(themeStore.colors.canvas ?? themeStore.surface)
    }
  }
}
