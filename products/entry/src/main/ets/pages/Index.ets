/**
 * App root — full Phase 1–4 integration over `WorkspaceShell`, reactive `@ObservedV2` stores,
 * and live `T3Runtime` Facade v3 RPC streams.
 *
 *   - Compact (<600vp, phone):  SessionList root -> tap thread to push chat; topBar has Back + Tools.
 *   - Medium  (600–840vp, fold): SessionList + Content split; Tools toggles Inspector pane.
 *   - Expanded (>=840vp, tablet/2in1): SessionList + Content + Tabbed Inspector side-by-side.
 */

import { WorkspaceShell, breakpointStore } from "uikit";
import {
  EnvironmentStore,
  ShellStore,
  ThreadStore,
  T3Runtime,
  T3RuntimeClient,
  themeStore,
  type CreateThreadOptions,
  type PairingInput,
  type ProjectRow,
  type ProviderInfoView,
  type ThreadRow,
} from "t3runtime";
import { Composer, NewChatSheet, SessionList, ThreadTimeline } from "chats";
import { EnvironmentList, PairingScreen, ThemeSettings } from "settings";
import { ForgeStore, IssueList, PullRequestList, UsageDashboard, WorkflowView } from "forge";
import {
  DiffReviewView,
  FileBrowser,
  GitPanel,
  PreviewView,
  TerminalView,
  WorkspaceStore,
  type PreviewTarget,
} from "workspace";

type InspectorTab = "git" | "diff" | "files" | "terminal" | "preview";
type ForgeTab = "prs" | "issues" | "workflows" | "usage";
type OverlayPage = "none" | "settings" | "forge" | "newChat" | "pair";

@Entry
@ComponentV2
struct Index {
  private envStore: EnvironmentStore = new EnvironmentStore();
  private shellStore: ShellStore = new ShellStore();
  private threadStore: ThreadStore = new ThreadStore();
  private workspaceStore: WorkspaceStore = new WorkspaceStore();
  private forgeStore: ForgeStore = new ForgeStore();

  @Local selectedThreadId: string = "";
  @Local activeOverlay: OverlayPage = "none";
  @Local inspectorTab: InspectorTab = "git";
  @Local forgeTab: ForgeTab = "prs";
  @Local showInspectorOverlay: boolean = false;
  @Local isBusy: boolean = false;
  @Local statusMessage: string = "";

  aboutToAppear(): void {
    this.envStore.bind(this.runtime(), (environmentId: string) => {
      if (environmentId.length > 0) {
        this.bindEnvironmentStores(environmentId);
      } else {
        this.shellStore.unbind();
        this.threadStore.unbind();
        this.workspaceStore.unbind();
        this.forgeStore.unbind();
        this.selectedThreadId = "";
      }
    });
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

  private bindEnvironmentStores(environmentId: string): void {
    if (environmentId.length === 0) {
      return;
    }
    this.shellStore.bind(this.runtime(), environmentId);
    this.forgeStore.bind(this.runtime(), environmentId);
    const cwd = this.shellStore.workspaceRootFor("");
    this.workspaceStore.bind(this.runtime(), environmentId, this.selectedThreadId, cwd);
  }

  private selectEnvironment(environmentId: string): void {
    this.envStore.select(environmentId);
    this.threadStore.unbind();
    this.selectedThreadId = "";
    this.showInspectorOverlay = false;
    this.bindEnvironmentStores(environmentId);
  }

  private selectThread(row: ThreadRow): void {
    const envId = this.envStore.selectedId;
    this.selectedThreadId = row.id;
    this.showInspectorOverlay = false;
    this.threadStore.bind(this.runtime(), envId, row.id);
    const cwd = this.shellStore.workspaceRootFor(row.projectId);
    this.workspaceStore.bind(this.runtime(), envId, row.id, cwd);
  }

  private send(text: string): void {
    this.threadStore.send(text);
  }

  private stop(): void {
    this.threadStore.stop();
  }

  private pair(input: PairingInput): void {
    this.isBusy = true;
    this.statusMessage = "Pairing…";
    T3RuntimeClient.shared()
      .registerPairing(input)
      .then((environmentId: string) => {
        this.statusMessage = `Paired: ${environmentId}`;
        this.activeOverlay = "none";
        this.selectEnvironment(environmentId);
      })
      .catch((error: Error) => {
        this.statusMessage = `Pairing failed: ${error instanceof Error ? error.message : String(error)}`;
      })
      .finally(() => {
        this.isBusy = false;
      });
  }

  private createThread(options: CreateThreadOptions): void {
    const envId = this.envStore.selectedId;
    if (envId.length === 0) {
      this.statusMessage = "Pair an environment first";
      return;
    }
    this.activeOverlay = "none";
    this.runtime()
      .createThread(envId, options)
      .then((threadId: string) => {
        this.selectedThreadId = threadId;
        this.threadStore.bind(this.runtime(), envId, threadId);
        const cwd = this.shellStore.workspaceRootFor(options.projectId);
        this.workspaceStore.bind(this.runtime(), envId, threadId, cwd);
      })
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

  private providers(): ProviderInfoView[] {
    return this.shellStore.overview !== null ? this.shellStore.overview.providers : [];
  }

  private currentThreadTitle(): string {
    if (this.threadStore.view !== null && this.threadStore.view.title.length > 0) {
      return this.threadStore.view.title;
    }
    for (let i = 0; i < this.shellStore.threads.length; i++) {
      if (this.shellStore.threads[i].id === this.selectedThreadId) {
        return this.shellStore.threads[i].title;
      }
    }
    return "T3 Code";
  }

  private activeCwd(): string {
    if (this.threadStore.view !== null) {
      if (this.threadStore.view.worktreePath.length > 0) {
        return this.threadStore.view.worktreePath;
      }
      if (this.threadStore.view.projectId.length > 0) {
        return this.shellStore.workspaceRootFor(this.threadStore.view.projectId);
      }
    }
    return this.shellStore.workspaceRootFor("");
  }

  private ensureWorkspaceBound(): void {
    const envId = this.envStore.selectedId;
    if (envId.length === 0) {
      return;
    }
    this.workspaceStore.bind(this.runtime(), envId, this.selectedThreadId, this.activeCwd());
  }

  private showContentOnPhone(): boolean {
    return this.envStore.environments.length === 0 || this.selectedThreadId.length > 0;
  }

  @Builder
  topBar() {
    Row({ space: 6 }) {
      if (breakpointStore.isCompact && (this.selectedThreadId.length > 0 || this.showInspectorOverlay)) {
        Button("←")
          .fontSize(14)
          .height(30)
          .backgroundColor(themeStore.colors.secondary ?? themeStore.surface)
          .fontColor(themeStore.text)
          .onClick(() => {
            if (this.showInspectorOverlay) {
              this.showInspectorOverlay = false;
            } else {
              this.selectedThreadId = "";
              this.threadStore.unbind();
            }
          })
      }

      Text(this.selectedThreadId.length > 0 ? this.currentThreadTitle() : "T3 Code")
        .fontSize(16)
        .fontWeight(FontWeight.Bold)
        .fontColor(themeStore.text)
        .maxLines(1)
        .textOverflow({ overflow: TextOverflow.Ellipsis })
        .layoutWeight(1)

      if (!breakpointStore.isExpanded && this.envStore.environments.length > 0) {
        Button(this.showInspectorOverlay ? "Chat" : "Tools")
          .fontSize(12)
          .height(30)
          .backgroundColor(
            this.showInspectorOverlay ? themeStore.accent : (themeStore.colors.secondary ?? themeStore.surface),
          )
          .fontColor(this.showInspectorOverlay ? "#ffffff" : themeStore.text)
          .onClick(() => {
            this.showInspectorOverlay = !this.showInspectorOverlay;
            if (this.showInspectorOverlay) {
              this.ensureWorkspaceBound();
            }
          })
      }

      Button("New")
        .fontSize(12)
        .height(30)
        .backgroundColor(themeStore.colors.secondary ?? themeStore.surface)
        .fontColor(themeStore.text)
        .onClick(() => {
          this.shellStore.refreshOverview();
          this.activeOverlay = "newChat";
        })

      Button("Forge")
        .fontSize(12)
        .height(30)
        .backgroundColor(themeStore.colors.secondary ?? themeStore.surface)
        .fontColor(themeStore.text)
        .onClick(() => {
          if (this.envStore.selectedId.length > 0) {
            this.forgeStore.bind(this.runtime(), this.envStore.selectedId);
            this.forgeStore.refresh();
          }
          this.activeOverlay = "forge";
        })

      Button("⚙")
        .fontSize(15)
        .height(30)
        .width(38)
        .padding(0)
        .backgroundColor(themeStore.colors.secondary ?? themeStore.surface)
        .fontColor(themeStore.text)
        .onClick(() => {
          this.activeOverlay = "settings";
        })
    }
    .width("100%")
    .padding({ left: 12, right: 10, top: 8, bottom: 8 })
    .backgroundColor(themeStore.surface)
  }

  @Builder
  pageHeader(title: string) {
    Row({ space: 8 }) {
      Text(title)
        .fontSize(18)
        .fontWeight(FontWeight.Bold)
        .fontColor(themeStore.text)
        .layoutWeight(1)
      Button("Close")
        .fontSize(13)
        .height(32)
        .backgroundColor(themeStore.colors.secondary ?? themeStore.surface)
        .fontColor(themeStore.text)
        .onClick(() => {
          this.activeOverlay = "none";
        })
    }
    .width("100%")
    .padding({ left: 16, right: 12, top: 10, bottom: 10 })
    .backgroundColor(themeStore.surface)
  }

  @Builder
  sidebar() {
    SessionList({
      environments: this.envStore.environments,
      threads: this.shellStore.threads,
      selectedEnvironmentId: this.envStore.selectedId,
      selectedThreadId: this.selectedThreadId,
      status: this.shellStore.status,
      onSelectEnvironment: (id: string) => {
        this.selectEnvironment(id);
      },
      onSelectThread: (row: ThreadRow) => {
        this.selectThread(row);
      },
      onNewChat: () => {
        this.shellStore.refreshOverview();
        this.activeOverlay = "newChat";
      },
      onAddEnvironment: () => {
        this.activeOverlay = "pair";
      },
    })
  }

  @Builder
  content() {
    if (this.envStore.environments.length === 0) {
      Column() {
        PairingScreen({
          busy: this.isBusy,
          externalStatus: this.statusMessage,
          onPair: (input: PairingInput) => {
            this.pair(input);
          },
        })
      }
      .width("100%")
      .height("100%")
      .justifyContent(FlexAlign.Center)
    } else if (this.selectedThreadId.length === 0) {
      Column({ space: 10 }) {
        Text("Select a thread or start a new chat")
          .fontSize(16)
          .fontColor(themeStore.textMuted)
        if (this.statusMessage.length > 0) {
          Text(this.statusMessage)
            .fontSize(12)
            .fontColor(themeStore.textMuted)
        }
        Button("New Chat")
          .fontSize(14)
          .backgroundColor(themeStore.accent)
          .fontColor("#ffffff")
          .onClick(() => {
            this.shellStore.refreshOverview();
            this.activeOverlay = "newChat";
          })
      }
      .layoutWeight(1)
      .justifyContent(FlexAlign.Center)
      .width("100%")
    } else {
      Column() {
        if (this.threadStore.error !== null && this.threadStore.error.length > 0) {
          Text(this.threadStore.error)
            .fontSize(12)
            .fontColor(themeStore.error)
            .width("100%")
            .padding({ left: 12, right: 12, top: 6, bottom: 6 })
            .backgroundColor(themeStore.colors.errorSurface ?? themeStore.surface)
        }
        ThreadTimeline({
          items: this.threadStore.view === null ? [] : this.threadStore.view.items,
          pendingRequests: this.threadStore.pendingRequests,
          isRunning: this.threadStore.isRunning,
          onRespondApproval: (requestId: string, decision: string) => {
            this.threadStore.respondApproval(requestId, decision);
          },
        })
        Divider()
        Composer({
          isRunning: this.threadStore.isRunning,
          onSend: (text: string) => {
            this.send(text);
          },
          onStop: () => {
            this.stop();
          },
        })
      }
      .width("100%")
      .height("100%")
    }
  }

  @Builder
  inspectorTabButton(tab: InspectorTab, label: string) {
    Button(label)
      .fontSize(11)
      .height(28)
      .layoutWeight(1)
      .backgroundColor(
        this.inspectorTab === tab ? themeStore.accent : (themeStore.colors.secondary ?? themeStore.surface),
      )
      .fontColor(this.inspectorTab === tab ? "#ffffff" : themeStore.text)
      .onClick(() => {
        this.inspectorTab = tab;
        this.ensureWorkspaceBound();
        if (tab === "terminal") {
          this.workspaceStore.connectTerminal();
        }
      })
  }

  @Builder
  inspector() {
    Column() {
      Row({ space: 4 }) {
        this.inspectorTabButton("git", "Git")
        this.inspectorTabButton("diff", "Diff")
        this.inspectorTabButton("files", "Files")
        this.inspectorTabButton("terminal", "Term")
        this.inspectorTabButton("preview", "Web")
      }
      .width("100%")
      .padding(6)
      .backgroundColor(themeStore.surface)

      Divider()

      if (this.inspectorTab === "git") {
        Column() {
          GitPanel({
            gitStatus: this.workspaceStore.gitStatus,
            commits: this.workspaceStore.commits,
            loading: this.workspaceStore.loading,
            onSelectFile: (path: string) => {
              this.workspaceStore.openDiffByPath(path);
              this.inspectorTab = "diff";
            },
            onRefresh: () => {
              this.ensureWorkspaceBound();
              this.workspaceStore.refresh();
            },
            onPull: () => {
              this.workspaceStore.pull();
            },
          })
        }
        .layoutWeight(1)
        .width("100%")
      } else if (this.inspectorTab === "diff") {
        Column() {
          DiffReviewView({ diff: this.workspaceStore.selectedDiff })
        }
        .layoutWeight(1)
        .width("100%")
      } else if (this.inspectorTab === "files") {
        Column() {
          FileBrowser({
            tree: this.workspaceStore.fileTree,
            currentDirectory: this.workspaceStore.currentDirectory,
            fileContent: this.workspaceStore.selectedFileContent,
            onOpenDirectory: (dir: string) => {
              this.workspaceStore.loadDirectory(dir);
            },
            onSelectFile: (path: string) => {
              this.workspaceStore.openFile(path);
            },
            onCloseFile: () => {
              this.workspaceStore.closeFile();
            },
          })
        }
        .layoutWeight(1)
        .width("100%")
      } else if (this.inspectorTab === "terminal") {
        Column() {
          TerminalView({
            output: this.workspaceStore.terminalOutput,
            connected: this.workspaceStore.terminalConnected,
            onConnect: () => {
              this.ensureWorkspaceBound();
              this.workspaceStore.connectTerminal();
            },
            onSendInput: (data: string) => {
              this.workspaceStore.sendTerminalInput(data);
            },
            onClear: () => {
              this.workspaceStore.clearTerminalBuffer();
            },
          })
        }
        .layoutWeight(1)
        .width("100%")
      } else {
        Column() {
          PreviewView({
            sessions: this.workspaceStore.previews,
            target: this.workspaceStore.preview,
            onSelectTarget: (target: PreviewTarget) => {
              this.workspaceStore.openPreview(target);
            },
          })
        }
        .layoutWeight(1)
        .width("100%")
      }
    }
    .width("100%")
    .height("100%")
    .backgroundColor(themeStore.colors.sidebar ?? themeStore.surface)
  }

  @Builder
  forgeTabButton(tab: ForgeTab, label: string) {
    Button(label)
      .fontSize(12)
      .height(32)
      .layoutWeight(1)
      .backgroundColor(
        this.forgeTab === tab ? themeStore.accent : (themeStore.colors.secondary ?? themeStore.surface),
      )
      .fontColor(this.forgeTab === tab ? "#ffffff" : themeStore.text)
      .onClick(() => {
        this.forgeTab = tab;
      })
  }

  @Builder
  forgePage() {
    Column() {
      this.pageHeader("Forge & Usage")
      Row({ space: 6 }) {
        this.forgeTabButton("prs", `PRs (${this.forgeStore.pullRequests.length})`)
        this.forgeTabButton("issues", `Issues (${this.forgeStore.issues.length})`)
        this.forgeTabButton("workflows", `Runs (${this.forgeStore.workflows.length})`)
        this.forgeTabButton("usage", "Usage")
      }
      .width("100%")
      .padding({ left: 12, right: 12, top: 8, bottom: 8 })

      Divider()

      if (this.forgeStore.error !== null && this.forgeStore.error.length > 0) {
        Text(this.forgeStore.error)
          .fontSize(12)
          .fontColor(themeStore.error)
          .width("100%")
          .padding(10)
      }

      if (this.forgeTab === "prs") {
        Column() {
          PullRequestList({
            pullRequests: this.forgeStore.pullRequests,
            onSelect: (_id: string) => {
              this.forgeStore.refresh();
            },
          })
        }
        .layoutWeight(1)
        .width("100%")
      } else if (this.forgeTab === "issues") {
        Column() {
          IssueList({
            issues: this.forgeStore.issues,
            onSelect: (_id: string) => {
              this.forgeStore.refresh();
            },
          })
        }
        .layoutWeight(1)
        .width("100%")
      } else if (this.forgeTab === "workflows") {
        Column() {
          WorkflowView({ runs: this.forgeStore.workflows })
        }
        .layoutWeight(1)
        .width("100%")
      } else {
        Column() {
          UsageDashboard({ usage: this.forgeStore.usage, usageList: this.forgeStore.usageList })
        }
        .layoutWeight(1)
        .width("100%")
      }
    }
    .width("100%")
    .height("100%")
    .backgroundColor(themeStore.colors.canvas ?? themeStore.surface)
  }

  @Builder
  settingsPage() {
    Column() {
      this.pageHeader("Settings")
      Divider()
      Scroll() {
        Column({ space: 16 }) {
          PairingScreen({
            busy: this.isBusy,
            externalStatus: this.statusMessage,
            onPair: (input: PairingInput) => {
              this.pair(input);
            },
          })
          Divider()
          EnvironmentList({
            environments: this.envStore.environments,
            selectedId: this.envStore.selectedId,
            onSelect: (id: string) => {
              this.selectEnvironment(id);
              this.activeOverlay = "none";
            },
            onRemove: (id: string) => {
              this.removeEnvironment(id);
            },
            onRetry: (id: string) => {
              this.retryEnvironment(id);
            },
          })
          Divider()
          ThemeSettings()
        }
        .width("100%")
        .padding({ bottom: 24 })
      }
      .align(Alignment.TopStart)
      .layoutWeight(1)
      .width("100%")
    }
    .width("100%")
    .height("100%")
    .backgroundColor(themeStore.colors.canvas ?? themeStore.surface)
  }

  @Builder
  pairPage() {
    Column() {
      this.pageHeader("Pair New Environment")
      Divider()
      PairingScreen({
        busy: this.isBusy,
        externalStatus: this.statusMessage,
        onPair: (input: PairingInput) => {
          this.pair(input);
        },
      })
    }
    .width("100%")
    .height("100%")
    .backgroundColor(themeStore.colors.canvas ?? themeStore.surface)
  }

  @Builder
  newChatPage() {
    Column() {
      this.pageHeader("New Chat")
      Divider()
      NewChatSheet({
        projects: this.projects(),
        providers: this.providers(),
        onCreate: (options: CreateThreadOptions) => {
          this.createThread(options);
        },
        onDismiss: () => {
          this.activeOverlay = "none";
        },
      })
    }
    .width("100%")
    .height("100%")
    .backgroundColor(themeStore.colors.canvas ?? themeStore.surface)
  }

  build() {
    Stack() {
      if (this.activeOverlay === "settings") {
        this.settingsPage()
      } else if (this.activeOverlay === "forge") {
        this.forgePage()
      } else if (this.activeOverlay === "newChat") {
        this.newChatPage()
      } else if (this.activeOverlay === "pair") {
        this.pairPage()
      } else {
        Column() {
          this.topBar()
          Divider()
          Column() {
            WorkspaceShell({
              showContentInCompact: this.showContentOnPhone(),
              showInspectorOverlay: this.showInspectorOverlay,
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
          .layoutWeight(1)
          .width("100%")
        }
        .width("100%")
        .height("100%")
      }
    }
    .width("100%")
    .height("100%")
    .backgroundColor(themeStore.colors.canvas ?? themeStore.surface)
  }
}
