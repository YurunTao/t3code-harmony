/**
 * Official T3 Code Home / Sidebar (`apps/mobile-nitro/src/features/home/HomeScreen.tsx` & `ThreadListRow.tsx`):
 *  - Environment pill selector strip with live phase dot + Cloud/Local indicator
 *  - Filter tabs (Active / All / Settled / Archived) + Project Folder grouping toggle
 *  - Search bar filtering by title, branch, or project name
 *  - Collapsible Project Folder headers with deterministic colored Monogram badges & per-project `+`
 *  - Rich Thread rows: status dots (working / approval / user_input / error / unread), relative time,
 *    branch + model + PR badge, pinned star, and inline `⋯` actions (Pin, Settle, Archive, Delete)
 */

import {
  preferencesStore,
  themeStore,
  type EnvironmentSummary,
  type ProjectRow,
  type ThreadRow,
} from "t3runtime";
import { breakpointStore } from "uikit";

type FilterBucket = "active" | "all" | "settled" | "archived";

interface BucketCounts {
  readonly active: number;
  readonly all: number;
  readonly settled: number;
  readonly archived: number;
}

interface ProjectGroup {
  readonly projectId: string;
  readonly title: string;
  readonly monogramInitial: string;
  readonly monogramBg: string;
  readonly monogramFg: string;
  readonly threads: ThreadRow[];
}

function phaseColor(phase: string): string {
  if (phase === "connected") {
    return themeStore.p.online;
  }
  if (phase === "connecting" || phase === "backoff") {
    return themeStore.p.working;
  }
  if (phase === "blocked") {
    return themeStore.p.danger;
  }
  return themeStore.p.tertiary;
}

function threadStatusDotColor(row: ThreadRow): string {
  if (row.status === "approval") {
    return themeStore.p.request;
  }
  if (row.status === "user_input") {
    return themeStore.p.input;
  }
  if (row.status === "running" || row.status === "preparing" || row.status === "queued" || row.status === "waiting") {
    return themeStore.p.working;
  }
  if (row.status === "error") {
    return themeStore.p.danger;
  }
  if (row.unread) {
    return themeStore.p.done;
  }
  return "";
}

function prStateColor(state: string): string {
  const s = state.toLowerCase();
  if (s === "merged") {
    return themeStore.p.merged;
  }
  if (s === "closed") {
    return themeStore.p.closed;
  }
  if (s === "draft") {
    return themeStore.p.draft;
  }
  return themeStore.p.done;
}

@ComponentV2
export struct SessionList {
  @Param environments: EnvironmentSummary[] = [];
  @Param projects: ProjectRow[] = [];
  @Param threads: ThreadRow[] = [];
  @Param selectedEnvironmentId: string = "";
  @Param selectedThreadId: string = "";
  @Param status: string = "empty";
  @Event onSelectEnvironment: (environmentId: string) => void = (): void => {};
  @Event onSelectThread: (row: ThreadRow) => void = (): void => {};
  @Event onNewChat: (projectId?: string) => void = (): void => {};
  @Event onAddEnvironment: () => void = (): void => {};
  @Event onPinThread: (threadId: string, pinned: boolean) => void = (): void => {};
  @Event onSettleThread: (threadId: string, settled: boolean) => void = (): void => {};
  @Event onArchiveThread: (threadId: string, archived: boolean) => void = (): void => {};
  @Event onDeleteThread: (threadId: string) => void = (): void => {};

  @Local filterText: string = "";
  @Local bucket: FilterBucket = "active";
  @Local groupByProject: boolean = true;
  @Local collapsedProjects: Record<string, boolean> = {};
  @Local actionMenuThreadId: string = "";

  @Computed
  get projectLookup(): Map<string, ProjectRow> {
    const map = new Map<string, ProjectRow>();
    for (let i = 0; i < this.projects.length; i++) {
      map.set(this.projects[i].id, this.projects[i]);
    }
    return map;
  }

  @Computed
  get bucketCounts(): BucketCounts {
    let active = 0;
    let settled = 0;
    let archived = 0;
    for (let i = 0; i < this.threads.length; i++) {
      const row = this.threads[i];
      if (row.archived) {
        archived += 1;
      } else if (row.settled) {
        settled += 1;
      } else {
        active += 1;
      }
    }
    return { active, all: this.threads.length, settled, archived };
  }

  @Computed
  get filteredThreadsList(): ThreadRow[] {
    const query = this.filterText.trim().toLowerCase();
    const pMap = this.projectLookup;
    const list: ThreadRow[] = [];

    for (let i = 0; i < this.threads.length; i++) {
      const row = this.threads[i];
      if (this.bucket === "active" && (row.archived || row.settled)) {
        continue;
      }
      if (this.bucket === "settled" && (!row.settled || row.archived)) {
        continue;
      }
      if (this.bucket === "archived" && !row.archived) {
        continue;
      }
      if (query.length > 0) {
        const proj = pMap.get(row.projectId);
        const projTitle = proj !== undefined ? proj.title.toLowerCase() : "";
        const match =
          row.title.toLowerCase().includes(query) ||
          row.branch.toLowerCase().includes(query) ||
          projTitle.includes(query);
        if (!match) {
          continue;
        }
      }
      list.push(row);
    }

    list.sort((a: ThreadRow, b: ThreadRow) => {
      if (a.pinned !== b.pinned) {
        return a.pinned ? -1 : 1;
      }
      const aBusy = a.status === "running" || a.status === "approval" || a.status === "user_input";
      const bBusy = b.status === "running" || b.status === "approval" || b.status === "user_input";
      if (aBusy !== bBusy) {
        return aBusy ? -1 : 1;
      }
      return a.updatedAt < b.updatedAt ? 1 : a.updatedAt > b.updatedAt ? -1 : 0;
    });
    return list;
  }

  @Computed
  get groupedProjectList(): ProjectGroup[] {
    const filtered = this.filteredThreadsList;
    const pMap = this.projectLookup;
    const bucketMap = new Map<string, ThreadRow[]>();
    const order: string[] = [];

    for (let i = 0; i < filtered.length; i++) {
      const row = filtered[i];
      const pid = row.projectId.length > 0 ? row.projectId : "__ungrouped__";
      const arr = bucketMap.get(pid);
      if (arr !== undefined) {
        arr.push(row);
      } else {
        bucketMap.set(pid, [row]);
        order.push(pid);
      }
    }

    const groups: ProjectGroup[] = [];
    for (let i = 0; i < order.length; i++) {
      const pid = order[i];
      const proj = pMap.get(pid);
      const rows = bucketMap.get(pid) ?? [];
      groups.push({
        projectId: pid === "__ungrouped__" ? "" : pid,
        title: proj !== undefined ? proj.title : "Workspace",
        monogramInitial: proj !== undefined ? proj.monogramInitial : "W",
        monogramBg: proj !== undefined ? proj.monogramBg : `${themeStore.p.primary}26`,
        monogramFg: proj !== undefined ? proj.monogramFg : themeStore.p.primary,
        threads: rows,
      });
    }
    return groups;
  }

  private isProjectCollapsed(projectId: string): boolean {
    return this.collapsedProjects[projectId] === true;
  }

  private toggleProject(projectId: string): void {
    const next: Record<string, boolean> = {};
    const keys = Object.keys(this.collapsedProjects);
    for (let i = 0; i < keys.length; i++) {
      next[keys[i]] = this.collapsedProjects[keys[i]];
    }
    next[projectId] = !this.isProjectCollapsed(projectId);
    this.collapsedProjects = next;
  }

  @Builder
  threadItemRow(row: ThreadRow, showMonogram: boolean) {
    Column({ space: 0 }) {
      Row({ space: 10 }) {
        // Left indicator: project monogram (flat mode) or status dot (grouped mode)
        if (showMonogram && preferencesStore.showRowMonogram) {
          Column() {
            Text(
              (this.projectLookup.get(row.projectId)?.monogramInitial ?? "T"),
            )
              .fontSize(11)
              .fontWeight(FontWeight.Bold)
              .fontColor(this.projectLookup.get(row.projectId)?.monogramFg ?? themeStore.p.primary)
          }
          .width(24)
          .height(24)
          .borderRadius(7)
          .backgroundColor(this.projectLookup.get(row.projectId)?.monogramBg ?? `${themeStore.p.primary}26`)
          .justifyContent(FlexAlign.Center)
          .alignItems(HorizontalAlign.Center)
          .margin({ top: 1 })
        }

        Column({ space: preferencesStore.threadRowCompact ? 2 : 3 }) {
          Row({ space: 6 }) {
            if (threadStatusDotColor(row).length > 0) {
              Column()
                .width(7)
                .height(7)
                .borderRadius(4)
                .backgroundColor(threadStatusDotColor(row))
            }
            if (row.pinned) {
              Text("★")
                .fontSize(11)
                .fontColor(themeStore.p.warningForeground)
            }
            Text(row.title)
              .fontSize(preferencesStore.threadRowCompact ? 13 : 15)
              .lineHeight(preferencesStore.threadRowCompact ? 17 : 20)
              .fontWeight(row.id === this.selectedThreadId || row.unread ? FontWeight.Bold : FontWeight.Medium)
              .fontColor(
                row.id === this.selectedThreadId
                  ? themeStore.p.threadSelectedForeground
                  : themeStore.p.drawerForeground,
              )
              .maxLines(preferencesStore.threadRowUniformHeight ? 1 : 2)
              .textOverflow({ overflow: TextOverflow.Ellipsis })
              .layoutWeight(1)

            if (preferencesStore.showRowTime && row.relativeTime.length > 0) {
              Text(row.relativeTime)
                .fontSize(12)
                .fontColor(
                  row.id === this.selectedThreadId
                    ? themeStore.p.threadSelectedForegroundMuted
                    : themeStore.p.tertiary,
                )
            }
          }
          .width("100%")
          .alignItems(VerticalAlign.Center)

          // Sub-row: status text, branch, model, PR badge
          Row({ space: 6 }) {
            if (row.status === "approval") {
              Text("Approval")
                .fontSize(11)
                .fontWeight(FontWeight.Medium)
                .fontColor(themeStore.p.request)
            } else if (row.status === "user_input") {
              Text("Question")
                .fontSize(11)
                .fontWeight(FontWeight.Medium)
                .fontColor(themeStore.p.input)
            } else if (row.status === "running" || row.status === "waiting" || row.status === "preparing") {
              Text("Working…")
                .fontSize(11)
                .fontWeight(FontWeight.Medium)
                .fontColor(themeStore.p.working)
            } else if (row.status === "error") {
              Text("Failed")
                .fontSize(11)
                .fontWeight(FontWeight.Medium)
                .fontColor(themeStore.p.danger)
            }

            if (preferencesStore.showRowBranch && row.branch.length > 0) {
              Text(`⎇ ${row.branch}`)
                .fontSize(11)
                .fontColor(
                  row.id === this.selectedThreadId
                    ? themeStore.p.threadSelectedForegroundMuted
                    : themeStore.p.drawerForegroundMuted,
                )
                .maxLines(1)
                .textOverflow({ overflow: TextOverflow.Ellipsis })
                .constraintSize({ maxWidth: 110 })
            }

            if (preferencesStore.showRowModel && row.modelName.length > 0) {
              Text(row.modelName)
                .fontSize(11)
                .fontColor(
                  row.id === this.selectedThreadId
                    ? themeStore.p.threadSelectedForegroundMuted
                    : themeStore.p.tertiary,
                )
                .maxLines(1)
                .textOverflow({ overflow: TextOverflow.Ellipsis })
                .layoutWeight(1)
            } else {
              Blank()
            }

            if (preferencesStore.showRowPr && row.prNumber > 0) {
              Text(`#${row.prNumber}`)
                .fontSize(11)
                .fontWeight(FontWeight.Medium)
                .fontColor(prStateColor(row.prState))
                .padding({ left: 6, right: 6, top: 1, bottom: 1 })
                .borderRadius(6)
                .backgroundColor(`${prStateColor(row.prState)}1f`)
            }

            Button("⋯")
              .fontSize(14)
              .width(26)
              .height(22)
              .padding(0)
              .borderRadius(8)
              .backgroundColor("transparent")
              .fontColor(themeStore.p.tertiary)
              .onClick(() => {
                this.actionMenuThreadId = this.actionMenuThreadId === row.id ? "" : row.id;
              })
          }
          .width("100%")
          .alignItems(VerticalAlign.Center)
        }
        .alignItems(HorizontalAlign.Start)
        .layoutWeight(1)
      }
      .width("100%")
      .alignItems(VerticalAlign.Top)
      .padding({ left: 12, right: 10, top: 10, bottom: 10 })
      .borderRadius(14)
      .backgroundColor(
        row.id === this.selectedThreadId ? themeStore.p.threadSelected : "transparent",
      )
      .onClick(() => {
        this.actionMenuThreadId = "";
        this.onSelectThread(row);
      })

      // Inline quick action bar when `⋯` is tapped
      if (this.actionMenuThreadId === row.id) {
        Row({ space: 6 }) {
          Button(row.pinned ? "Unpin" : "Pin")
            .fontSize(11)
            .height(28)
            .borderRadius(10)
            .layoutWeight(1)
            .backgroundColor(themeStore.p.cardAlt)
            .fontColor(themeStore.p.foreground)
            .onClick(() => {
              this.actionMenuThreadId = "";
              this.onPinThread(row.id, !row.pinned);
            })
          Button(row.settled ? "Reopen" : "Settle")
            .fontSize(11)
            .height(28)
            .borderRadius(10)
            .layoutWeight(1)
            .backgroundColor(themeStore.p.cardAlt)
            .fontColor(themeStore.p.foreground)
            .onClick(() => {
              this.actionMenuThreadId = "";
              this.onSettleThread(row.id, !row.settled);
            })
          Button(row.archived ? "Unarchive" : "Archive")
            .fontSize(11)
            .height(28)
            .borderRadius(10)
            .layoutWeight(1)
            .backgroundColor(themeStore.p.cardAlt)
            .fontColor(themeStore.p.foreground)
            .onClick(() => {
              this.actionMenuThreadId = "";
              this.onArchiveThread(row.id, !row.archived);
            })
          Button("Delete")
            .fontSize(11)
            .height(28)
            .borderRadius(10)
            .layoutWeight(1)
            .backgroundColor(themeStore.p.dangerBackground)
            .fontColor(themeStore.p.danger)
            .onClick(() => {
              this.actionMenuThreadId = "";
              this.onDeleteThread(row.id);
            })
        }
        .width("100%")
        .padding({ left: 10, right: 10, bottom: 8 })
      }
    }
    .width("100%")
  }

  build() {
    Column({ space: 0 }) {
      // ---- Top Environment switcher pill strip ----
      Row({ space: 6 }) {
        Scroll() {
          Row({ space: 6 }) {
            ForEach(this.environments, (env: EnvironmentSummary) => {
              Row({ space: 6 }) {
                Column()
                  .width(7)
                  .height(7)
                  .borderRadius(4)
                  .backgroundColor(phaseColor(env.phase))
                Text(env.label.length > 0 ? env.label : env.environmentId.slice(0, 8))
                  .fontSize(13)
                  .fontWeight(env.environmentId === this.selectedEnvironmentId ? FontWeight.Bold : FontWeight.Normal)
                  .fontColor(
                    env.environmentId === this.selectedEnvironmentId
                      ? themeStore.p.foreground
                      : themeStore.p.muted,
                  )
                  .maxLines(1)
              }
              .height(32)
              .padding({ left: 10, right: 10 })
              .borderRadius(16)
              .backgroundColor(
                env.environmentId === this.selectedEnvironmentId
                  ? themeStore.p.groupedCard
                  : "transparent",
              )
              .border({
                width: 1,
                color:
                  env.environmentId === this.selectedEnvironmentId
                    ? themeStore.p.border
                    : themeStore.p.borderSubtle,
              })
              .onClick(() => {
                this.onSelectEnvironment(env.environmentId);
              })
            }, (env: EnvironmentSummary) => `${env.environmentId}-${env.phase}-${env.environmentId === this.selectedEnvironmentId ? 1 : 0}`)
          }
        }
        .scrollable(ScrollDirection.Horizontal)
        .scrollBar(BarState.Off)
        .layoutWeight(1)

        Button("+")
          .fontSize(17)
          .fontWeight(FontWeight.Medium)
          .width(32)
          .height(32)
          .padding(0)
          .borderRadius(16)
          .backgroundColor(themeStore.p.primary)
          .fontColor(themeStore.p.primaryForeground)
          .onClick(() => {
            this.onNewChat();
          })
      }
      .width("100%")
      .padding({ left: 12, right: 12, top: 8, bottom: 6 })

      // ---- Search bar + folder grouping toggle ----
      Row({ space: 6 }) {
        TextInput({ placeholder: "Search threads…", text: this.filterText })
          .fontSize(14)
          .height(36)
          .borderRadius(14)
          .layoutWeight(1)
          .backgroundColor(themeStore.p.inputBackground)
          .fontColor(themeStore.p.foreground)
          .placeholderColor(themeStore.p.placeholder)
          .onChange((value: string) => {
            this.filterText = value;
          })

        Button(this.groupByProject ? "Folders" : "List")
          .fontSize(11)
          .height(36)
          .padding({ left: 10, right: 10, top: 0, bottom: 0 })
          .borderRadius(14)
          .backgroundColor(this.groupByProject ? themeStore.p.groupedCard : themeStore.p.cardAlt)
          .fontColor(themeStore.p.secondary)
          .border({ width: 1, color: themeStore.p.borderSubtle })
          .onClick(() => {
            this.groupByProject = !this.groupByProject;
          })
      }
      .width("100%")
      .padding({ left: 12, right: 12, bottom: 6 })

      // ---- Official filter pills (Active / All / Settled / Archived) ----
      Scroll() {
        Row({ space: 4 }) {
          Button(`Active (${this.bucketCounts.active})`)
            .fontSize(11)
            .height(27)
            .padding({ left: 8, right: 8, top: 0, bottom: 0 })
            .borderRadius(14)
            .backgroundColor(this.bucket === "active" ? themeStore.p.primary : themeStore.p.cardAlt)
            .fontColor(this.bucket === "active" ? themeStore.p.primaryForeground : themeStore.p.muted)
            .onClick(() => {
              this.bucket = "active";
            })
          Button(`All (${this.bucketCounts.all})`)
            .fontSize(11)
            .height(27)
            .padding({ left: 8, right: 8, top: 0, bottom: 0 })
            .borderRadius(14)
            .backgroundColor(this.bucket === "all" ? themeStore.p.primary : themeStore.p.cardAlt)
            .fontColor(this.bucket === "all" ? themeStore.p.primaryForeground : themeStore.p.muted)
            .onClick(() => {
              this.bucket = "all";
            })
          Button(`Settled (${this.bucketCounts.settled})`)
            .fontSize(11)
            .height(27)
            .padding({ left: 8, right: 8, top: 0, bottom: 0 })
            .borderRadius(14)
            .backgroundColor(this.bucket === "settled" ? themeStore.p.primary : themeStore.p.cardAlt)
            .fontColor(this.bucket === "settled" ? themeStore.p.primaryForeground : themeStore.p.muted)
            .onClick(() => {
              this.bucket = "settled";
            })
          Button(`Archived (${this.bucketCounts.archived})`)
            .fontSize(11)
            .height(27)
            .padding({ left: 8, right: 8, top: 0, bottom: 0 })
            .borderRadius(14)
            .backgroundColor(this.bucket === "archived" ? themeStore.p.primary : themeStore.p.cardAlt)
            .fontColor(this.bucket === "archived" ? themeStore.p.primaryForeground : themeStore.p.muted)
            .onClick(() => {
              this.bucket = "archived";
            })
        }
      }
      .scrollable(ScrollDirection.Horizontal)
      .scrollBar(BarState.Off)
      .width("100%")
      .padding({ left: 12, right: 12, bottom: 8 })

      Divider().color(themeStore.p.borderSubtle)

      // ---- Threads list (grouped by Project Folder OR flat) ----
      if (this.filteredThreadsList.length === 0) {
        Column({ space: 10 }) {
          Text(
            this.selectedEnvironmentId.length === 0
              ? "No environment selected"
              : this.threads.length === 0
                ? "No threads yet"
                : "No matching threads",
          )
            .fontSize(15)
            .fontWeight(FontWeight.Medium)
            .fontColor(themeStore.p.muted)
          if (this.selectedEnvironmentId.length > 0) {
            Button("New Chat")
              .fontSize(14)
              .height(38)
              .borderRadius(14)
              .backgroundColor(themeStore.p.primary)
              .fontColor(themeStore.p.primaryForeground)
              .onClick(() => {
                this.onNewChat();
              })
          } else {
            Button("Connect Computer")
              .fontSize(14)
              .height(38)
              .borderRadius(14)
              .backgroundColor(themeStore.p.primary)
              .fontColor(themeStore.p.primaryForeground)
              .onClick(() => {
                this.onAddEnvironment();
              })
          }
        }
        .width("100%")
        .layoutWeight(1)
        .justifyContent(FlexAlign.Center)
        .alignItems(HorizontalAlign.Center)
        .padding(24)
      } else if (this.groupByProject) {
        List({ space: 4 }) {
          ForEach(this.groupedProjectList, (group: ProjectGroup) => {
            ListItem() {
              Column({ space: 2 }) {
                // Project folder header
                Row({ space: 8 }) {
                  Text(this.isProjectCollapsed(group.projectId) ? "▸" : "▾")
                    .fontSize(12)
                    .fontColor(themeStore.p.tertiary)
                    .width(12)
                  Column() {
                    Text(group.monogramInitial)
                      .fontSize(11)
                      .fontWeight(FontWeight.Bold)
                      .fontColor(group.monogramFg)
                  }
                  .width(22)
                  .height(22)
                  .borderRadius(6)
                  .backgroundColor(group.monogramBg)
                  .justifyContent(FlexAlign.Center)
                  .alignItems(HorizontalAlign.Center)

                  Text(group.title)
                    .fontSize(13)
                    .fontWeight(FontWeight.Bold)
                    .fontColor(themeStore.p.secondary)
                    .maxLines(1)
                    .textOverflow({ overflow: TextOverflow.Ellipsis })
                    .layoutWeight(1)

                  Text(`${group.threads.length}`)
                    .fontSize(11)
                    .fontColor(themeStore.p.tertiary)

                  Button("+")
                    .fontSize(15)
                    .width(26)
                    .height(24)
                    .padding(0)
                    .borderRadius(8)
                    .backgroundColor("transparent")
                    .fontColor(themeStore.p.muted)
                    .onClick(() => {
                      this.onNewChat(group.projectId.length > 0 ? group.projectId : undefined);
                    })
                }
                .width("100%")
                .padding({ left: 10, right: 8, top: 8, bottom: 4 })
                .onClick(() => {
                  this.toggleProject(group.projectId);
                })

                if (!this.isProjectCollapsed(group.projectId)) {
                  Column({ space: 2 }) {
                    ForEach(group.threads, (row: ThreadRow) => {
                      this.threadItemRow(row, false)
                    }, (row: ThreadRow) => `${row.id}-${row.status}-${row.updatedAt}-${row.pinned ? 1 : 0}-${this.selectedThreadId === row.id ? 1 : 0}-${this.actionMenuThreadId === row.id ? 1 : 0}`)
                  }
                  .width("100%")
                  .padding({ left: 10 })
                }
              }
              .width("100%")
            }
          }, (group: ProjectGroup) => `${group.projectId}-${group.threads.length}-${this.isProjectCollapsed(group.projectId) ? 1 : 0}`)
        }
        .cachedCount(6)
        .layoutWeight(1)
        .width("100%")
        .padding({
          left: 6,
          right: 6,
          top: 4,
          bottom: 12 + (breakpointStore.isCompact ? 0 : breakpointStore.bottomInsetVp),
        })
      } else {
        List({ space: 2 }) {
          ForEach(this.filteredThreadsList, (row: ThreadRow) => {
            ListItem() {
              this.threadItemRow(row, true)
            }
          }, (row: ThreadRow) => `${row.id}-${row.status}-${row.updatedAt}-${row.pinned ? 1 : 0}-${this.selectedThreadId === row.id ? 1 : 0}-${this.actionMenuThreadId === row.id ? 1 : 0}`)
        }
        .cachedCount(6)
        .layoutWeight(1)
        .width("100%")
        .padding({
          left: 6,
          right: 6,
          top: 4,
          bottom: 12 + (breakpointStore.isCompact ? 0 : breakpointStore.bottomInsetVp),
        })
      }

      if (this.status === "cached" || this.status === "synchronizing") {
        Text(`Syncing… (${this.status})`)
          .fontSize(11)
          .fontColor(themeStore.p.tertiary)
          .padding({ left: 14, right: 14, top: 4, bottom: 6 })
          .width("100%")
      }
    }
    .width("100%")
    .height("100%")
    .backgroundColor(themeStore.p.drawer)
  }
}
