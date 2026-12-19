/**
 * Official T3 Code Home / Sidebar (`apps/mobile-nitro/src/features/home/HomeScreen.tsx` & `ThreadListRow.tsx`):
 *  - Environment switcher pill strip with live phase dot + circular compose button (`+`)
 *  - Search bar with leading `search` vector icon + clear button + folder grouping toggle
 *  - Filter pills (Active / All / Settled / Archived)
 *  - Pull-to-refresh (`Refresh`) & native `ListItem().swipeAction` (Pin / Settle on swipe right;
 *    Archive / Delete on swipe left) across both Grouped and Flat modes
 *  - Crisp Tabler vector icons (`T3Icon`) & native HarmonyOS haptics (`hapticsManager`)
 */

import {
  activeLanguage,
  hapticsManager,
  localizeRelativeTime,
  preferencesStore,
  themeStore,
  tr,
  type EnvironmentSummary,
  type ProjectRow,
  type ThreadRow,
} from "t3runtime";
import { breakpointStore, T3Icon } from "uikit";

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

type FlatRowKind = "working_header" | "project_header" | "thread";

interface FlatListEntry {
  readonly kind: FlatRowKind;
  readonly key: string;
  readonly projectId: string;
  readonly title: string;
  readonly monogramInitial: string;
  readonly monogramBg: string;
  readonly monogramFg: string;
  readonly count: number;
  readonly thread: ThreadRow | null;
  readonly showMonogram: boolean;
  readonly indented: boolean;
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

function isBusyThread(row: ThreadRow): boolean {
  return (
    row.status === "running" ||
    row.status === "preparing" ||
    row.status === "queued" ||
    row.status === "waiting" ||
    row.status === "approval" ||
    row.status === "user_input"
  );
}

function threadStatusColor(row: ThreadRow): string {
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
  @Event onRefresh: () => void = (): void => {};
  @Event onPinThread: (threadId: string, pinned: boolean) => void = (): void => {};
  @Event onSettleThread: (threadId: string, settled: boolean) => void = (): void => {};
  @Event onArchiveThread: (threadId: string, archived: boolean) => void = (): void => {};
  @Event onDeleteThread: (threadId: string) => void = (): void => {};

  @Local filterText: string = "";
  @Local bucket: FilterBucket = "active";
  @Local groupByProject: boolean = true;
  @Local collapsedProjects: Record<string, boolean> = {};
  @Local actionMenuThreadId: string = "";
  @Local pendingConfirmKey: string = "";
  @Local refreshing: boolean = false;

  private refreshTimerId: number = -1;

  aboutToDisappear(): void {
    if (this.refreshTimerId !== -1) {
      clearTimeout(this.refreshTimerId);
      this.refreshTimerId = -1;
    }
  }

  private triggerRefresh(): void {
    hapticsManager.tap();
    this.refreshing = true;
    this.onRefresh();
    if (this.refreshTimerId !== -1) {
      clearTimeout(this.refreshTimerId);
    }
    this.refreshTimerId = setTimeout(() => {
      this.refreshTimerId = -1;
      this.refreshing = false;
    }, 650);
  }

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
      const aBusy = isBusyThread(a);
      const bBusy = isBusyThread(b);
      if (aBusy !== bBusy) {
        return aBusy ? -1 : 1;
      }
      return a.updatedAt < b.updatedAt ? 1 : a.updatedAt > b.updatedAt ? -1 : 0;
    });
    return list;
  }

  @Computed
  get workingShelfThreads(): ThreadRow[] {
    if (!preferencesStore.workingShelfEnabled || this.bucket !== "active") {
      return [];
    }
    const filtered = this.filteredThreadsList;
    const out: ThreadRow[] = [];
    for (let i = 0; i < filtered.length; i++) {
      if (isBusyThread(filtered[i])) {
        out.push(filtered[i]);
      }
    }
    return out;
  }

  @Computed
  get nonWorkingThreadsList(): ThreadRow[] {
    const shelf = this.workingShelfThreads;
    if (shelf.length === 0) {
      return this.filteredThreadsList;
    }
    const shelfIds = new Set<string>();
    for (let i = 0; i < shelf.length; i++) {
      shelfIds.add(shelf[i].id);
    }
    const out: ThreadRow[] = [];
    for (let i = 0; i < this.filteredThreadsList.length; i++) {
      const row = this.filteredThreadsList[i];
      if (!shelfIds.has(row.id)) {
        out.push(row);
      }
    }
    return out;
  }

  @Computed
  get groupedProjectList(): ProjectGroup[] {
    const filtered = this.nonWorkingThreadsList;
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
        title: proj !== undefined ? proj.title : tr("Workspace", "工作区"),
        monogramInitial: proj !== undefined ? proj.monogramInitial : "W",
        monogramBg: proj !== undefined ? proj.monogramBg : `${themeStore.p.primary}26`,
        monogramFg: proj !== undefined ? proj.monogramFg : themeStore.p.primary,
        threads: rows,
      });
    }
    return groups;
  }

  @Computed
  get flatEntries(): FlatListEntry[] {
    const entries: FlatListEntry[] = [];
    const shelf = this.workingShelfThreads;
    if (shelf.length > 0) {
      entries.push({
        kind: "working_header",
        key: "hdr-working",
        projectId: "",
        title: tr("WORKING", "运行中"),
        monogramInitial: "",
        monogramBg: "",
        monogramFg: "",
        count: shelf.length,
        thread: null,
        showMonogram: false,
        indented: false,
      });
      for (let i = 0; i < shelf.length; i++) {
        const row = shelf[i];
        entries.push({
          kind: "thread",
          key: `work-${row.id}`,
          projectId: row.projectId,
          title: row.title,
          monogramInitial: "",
          monogramBg: "",
          monogramFg: "",
          count: 0,
          thread: row,
          showMonogram: true,
          indented: false,
        });
      }
    }

    if (this.groupByProject) {
      const groups = this.groupedProjectList;
      for (let g = 0; g < groups.length; g++) {
        const group = groups[g];
        entries.push({
          kind: "project_header",
          key: `proj-${group.projectId || "none"}`,
          projectId: group.projectId,
          title: group.title,
          monogramInitial: group.monogramInitial,
          monogramBg: group.monogramBg,
          monogramFg: group.monogramFg,
          count: group.threads.length,
          thread: null,
          showMonogram: false,
          indented: false,
        });
        if (!this.isProjectCollapsed(group.projectId)) {
          for (let i = 0; i < group.threads.length; i++) {
            const row = group.threads[i];
            entries.push({
              kind: "thread",
              key: `g-${group.projectId}-${row.id}`,
              projectId: group.projectId,
              title: row.title,
              monogramInitial: "",
              monogramBg: "",
              monogramFg: "",
              count: 0,
              thread: row,
              showMonogram: false,
              indented: true,
            });
          }
        }
      }
    } else {
      const flat = this.nonWorkingThreadsList;
      for (let i = 0; i < flat.length; i++) {
        const row = flat[i];
        entries.push({
          kind: "thread",
          key: `f-${row.id}`,
          projectId: row.projectId,
          title: row.title,
          monogramInitial: "",
          monogramBg: "",
          monogramFg: "",
          count: 0,
          thread: row,
          showMonogram: true,
          indented: false,
        });
      }
    }
    return entries;
  }

  private isProjectCollapsed(projectId: string): boolean {
    return this.collapsedProjects[projectId] === true;
  }

  private toggleProject(projectId: string): void {
    hapticsManager.selection();
    const next: Record<string, boolean> = {};
    const keys = Object.keys(this.collapsedProjects);
    for (let i = 0; i < keys.length; i++) {
      next[keys[i]] = this.collapsedProjects[keys[i]];
    }
    next[projectId] = !this.isProjectCollapsed(projectId);
    this.collapsedProjects = next;
  }

  private entryCacheKey(entry: FlatListEntry): string {
    if (entry.kind === "working_header") {
      return `wh-${entry.count}-${activeLanguage()}`;
    }
    if (entry.kind === "project_header") {
      return `ph-${entry.projectId}-${entry.count}-${this.isProjectCollapsed(entry.projectId) ? 1 : 0}-${activeLanguage()}`;
    }
    const row = entry.thread;
    if (row === null) {
      return entry.key;
    }
    return `${entry.key}-${row.status}-${row.updatedAt}-${row.pinned ? 1 : 0}-${row.unread ? 1 : 0}-${this.selectedThreadId === row.id ? 1 : 0}-${this.actionMenuThreadId === row.id ? 1 : 0}-${this.pendingConfirmKey}-${activeLanguage()}-${preferencesStore.threadRowCompact ? 1 : 0}-${preferencesStore.threadRowUniformHeight ? 1 : 0}-${preferencesStore.showRowMonogram ? 1 : 0}-${preferencesStore.showRowBranch ? 1 : 0}-${preferencesStore.showRowModel ? 1 : 0}-${preferencesStore.showRowPr ? 1 : 0}-${preferencesStore.showRowTime ? 1 : 0}`;
  }

  @Builder
  swipeStartActions(row: ThreadRow) {
    Row({ space: 0 }) {
      Column({ space: 3 }) {
        T3Icon({
          name: row.pinned ? "pin_off" : "pin",
          iconSize: 18,
          color: "#ffffff",
        })
        Text(row.pinned ? tr("Unpin", "取消") : tr("Pin", "置顶"))
          .fontSize(10)
          .fontWeight(FontWeight.Medium)
          .fontColor("#ffffff")
      }
      .width(64)
      .height("100%")
      .justifyContent(FlexAlign.Center)
      .alignItems(HorizontalAlign.Center)
      .backgroundColor(themeStore.p.working)
      .borderRadius(12)
      .margin({ right: 4 })
      .onClick(() => {
        hapticsManager.selection();
        this.onPinThread(row.id, !row.pinned);
      })

      Column({ space: 3 }) {
        T3Icon({
          name: row.settled ? "circle_dot" : "circle_check",
          iconSize: 18,
          color: "#ffffff",
        })
        Text(row.settled ? tr("Reopen", "重开") : tr("Settle", "完结"))
          .fontSize(10)
          .fontWeight(FontWeight.Medium)
          .fontColor("#ffffff")
      }
      .width(64)
      .height("100%")
      .justifyContent(FlexAlign.Center)
      .alignItems(HorizontalAlign.Center)
      .backgroundColor(themeStore.p.done)
      .borderRadius(12)
      .margin({ right: 6 })
      .onClick(() => {
        hapticsManager.success();
        this.onSettleThread(row.id, !row.settled);
      })
    }
    .height("100%")
    .padding({ top: 2, bottom: 2 })
  }

  @Builder
  swipeEndActions(row: ThreadRow) {
    Row({ space: 0 }) {
      Column({ space: 3 }) {
        T3Icon({
          name: "archive",
          iconSize: 18,
          color: "#ffffff",
        })
        Text(row.archived ? tr("Restore", "恢复") : tr("Archive", "归档"))
          .fontSize(10)
          .fontWeight(FontWeight.Medium)
          .fontColor("#ffffff")
      }
      .width(64)
      .height("100%")
      .justifyContent(FlexAlign.Center)
      .alignItems(HorizontalAlign.Center)
      .backgroundColor(themeStore.p.warningForeground)
      .borderRadius(12)
      .margin({ left: 6 })
      .onClick(() => {
        hapticsManager.warning();
        this.onArchiveThread(row.id, !row.archived);
      })

      Column({ space: 3 }) {
        T3Icon({
          name: "trash",
          iconSize: 18,
          color: "#ffffff",
        })
        Text(tr("Delete", "删除"))
          .fontSize(10)
          .fontWeight(FontWeight.Medium)
          .fontColor("#ffffff")
      }
      .width(64)
      .height("100%")
      .justifyContent(FlexAlign.Center)
      .alignItems(HorizontalAlign.Center)
      .backgroundColor(themeStore.p.danger)
      .borderRadius(12)
      .margin({ left: 4 })
      .onClick(() => {
        hapticsManager.warning();
        this.onDeleteThread(row.id);
      })
    }
    .height("100%")
    .padding({ top: 2, bottom: 2 })
  }

  @Builder
  threadItemRow(row: ThreadRow, showMonogram: boolean, indented: boolean) {
    Column({ space: 0 }) {
      Row({ space: 10 }) {
        // Left indicator: project monogram (flat/working mode)
        if (showMonogram && preferencesStore.showRowMonogram) {
          Column() {
            Text(this.projectLookup.get(row.projectId)?.monogramInitial ?? "T")
              .fontSize(11)
              .fontWeight(FontWeight.Bold)
              .fontColor(this.projectLookup.get(row.projectId)?.monogramFg ?? themeStore.p.primary)
          }
          .width(22)
          .height(22)
          .borderRadius(7)
          .backgroundColor(this.projectLookup.get(row.projectId)?.monogramBg ?? `${themeStore.p.primary}26`)
          .justifyContent(FlexAlign.Center)
          .alignItems(HorizontalAlign.Center)
          .margin({ top: 1 })
        }

        Column({ space: preferencesStore.threadRowCompact ? 2 : 3 }) {
          Row({ space: 5 }) {
            if (row.status === "approval") {
              T3Icon({ name: "shield_question", iconSize: 13, color: themeStore.p.request })
            } else if (row.status === "user_input") {
              T3Icon({ name: "message_question", iconSize: 13, color: themeStore.p.input })
            } else if (row.status === "running" || row.status === "preparing" || row.status === "queued" || row.status === "waiting") {
              T3Icon({ name: "circle_dashed", iconSize: 13, color: themeStore.p.working })
            } else if (row.status === "error") {
              T3Icon({ name: "alert_circle", iconSize: 13, color: themeStore.p.danger })
            } else if (row.unread) {
              Column()
                .width(7)
                .height(7)
                .borderRadius(4)
                .backgroundColor(themeStore.p.done)
            }

            if (row.pinned) {
              T3Icon({ name: "star_filled", iconSize: 11, color: themeStore.p.warningForeground })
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
              Text(localizeRelativeTime(row.relativeTime))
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

          // Sub-row: status text, branch, model, PR badge, overflow menu
          Row({ space: 6 }) {
            if (row.status === "approval") {
              Text(tr("Approval", "待审批"))
                .fontSize(11)
                .fontWeight(FontWeight.Medium)
                .fontColor(themeStore.p.request)
            } else if (row.status === "user_input") {
              Text(tr("Input", "待回复"))
                .fontSize(11)
                .fontWeight(FontWeight.Medium)
                .fontColor(themeStore.p.input)
            } else if (row.status === "running" || row.status === "waiting" || row.status === "preparing") {
              Text(tr("Working…", "运行中…"))
                .fontSize(11)
                .fontWeight(FontWeight.Medium)
                .fontColor(themeStore.p.working)
            } else if (row.status === "queued") {
              Text(tr("Queued", "排队中"))
                .fontSize(11)
                .fontWeight(FontWeight.Medium)
                .fontColor(themeStore.p.working)
            } else if (row.status === "error") {
              Text(tr("Failed", "失败"))
                .fontSize(11)
                .fontWeight(FontWeight.Medium)
                .fontColor(themeStore.p.danger)
            }

            if (preferencesStore.showRowBranch && row.branch.length > 0) {
              Row({ space: 2 }) {
                T3Icon({
                  name: "git_branch",
                  iconSize: 11,
                  color:
                    row.id === this.selectedThreadId
                      ? themeStore.p.threadSelectedForegroundMuted
                      : themeStore.p.drawerForegroundMuted,
                })
                Text(row.branch)
                  .fontSize(11)
                  .fontColor(
                    row.id === this.selectedThreadId
                      ? themeStore.p.threadSelectedForegroundMuted
                      : themeStore.p.drawerForegroundMuted,
                  )
                  .maxLines(1)
                  .textOverflow({ overflow: TextOverflow.Ellipsis })
                  .constraintSize({ maxWidth: 96 })
              }
              .alignItems(VerticalAlign.Center)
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
              Row({ space: 2 }) {
                T3Icon({ name: "git_pr", iconSize: 10, color: prStateColor(row.prState) })
                Text(`#${row.prNumber}`)
                  .fontSize(11)
                  .fontWeight(FontWeight.Medium)
                  .fontColor(prStateColor(row.prState))
              }
              .padding({ left: 5, right: 5, top: 1, bottom: 1 })
              .borderRadius(6)
              .backgroundColor(`${prStateColor(row.prState)}1f`)
            }

            Row() {
              T3Icon({
                name: "dots",
                iconSize: 14,
                color:
                  row.id === this.selectedThreadId
                    ? themeStore.p.threadSelectedForegroundMuted
                    : themeStore.p.tertiary,
              })
            }
            .width(26)
            .height(22)
            .borderRadius(8)
            .justifyContent(FlexAlign.Center)
            .alignItems(VerticalAlign.Center)
            .onClick(() => {
              hapticsManager.tap();
              this.pendingConfirmKey = "";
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
      .padding({
        left: indented ? 24 : 12,
        right: 10,
        top: preferencesStore.threadRowCompact ? 7 : 10,
        bottom: preferencesStore.threadRowCompact ? 7 : 10,
      })
      .borderRadius(16)
      .backgroundColor(
        row.id === this.selectedThreadId ? themeStore.p.threadSelected : "transparent",
      )
      .onClick(() => {
        hapticsManager.selection();
        this.actionMenuThreadId = "";
        this.pendingConfirmKey = "";
        this.onSelectThread(row);
      })

      // Inline quick action bar when `⋯` is tapped (convenient on tablet/2in1)
      if (this.actionMenuThreadId === row.id) {
        Row({ space: 6 }) {
          Button(row.pinned ? tr("Unpin", "取消置顶") : tr("Pin", "置顶"))
            .fontSize(11)
            .height(28)
            .borderRadius(10)
            .layoutWeight(1)
            .backgroundColor(themeStore.p.cardAlt)
            .fontColor(themeStore.p.foreground)
            .onClick(() => {
              hapticsManager.selection();
              this.actionMenuThreadId = "";
              this.pendingConfirmKey = "";
              this.onPinThread(row.id, !row.pinned);
            })
          Button(row.settled ? tr("Reopen", "重新打开") : tr("Settle", "完结"))
            .fontSize(11)
            .height(28)
            .borderRadius(10)
            .layoutWeight(1)
            .backgroundColor(themeStore.p.cardAlt)
            .fontColor(themeStore.p.foreground)
            .onClick(() => {
              hapticsManager.success();
              this.actionMenuThreadId = "";
              this.pendingConfirmKey = "";
              this.onSettleThread(row.id, !row.settled);
            })
          Button(
            this.pendingConfirmKey === `archive:${row.id}`
              ? tr("Confirm?", "确认归档?")
              : row.archived
                ? tr("Restore", "取消归档")
                : tr("Archive", "归档"),
          )
            .fontSize(11)
            .height(28)
            .borderRadius(10)
            .layoutWeight(1)
            .backgroundColor(
              this.pendingConfirmKey === `archive:${row.id}`
                ? themeStore.p.warningBackground
                : themeStore.p.cardAlt,
            )
            .fontColor(
              this.pendingConfirmKey === `archive:${row.id}`
                ? themeStore.p.warningForeground
                : themeStore.p.foreground,
            )
            .onClick(() => {
              hapticsManager.warning();
              if (!row.archived && preferencesStore.confirmThreadArchive && this.pendingConfirmKey !== `archive:${row.id}`) {
                this.pendingConfirmKey = `archive:${row.id}`;
                return;
              }
              this.actionMenuThreadId = "";
              this.pendingConfirmKey = "";
              this.onArchiveThread(row.id, !row.archived);
            })
          Button(
            this.pendingConfirmKey === `delete:${row.id}`
              ? tr("Confirm?", "确认删除?")
              : tr("Delete", "删除"),
          )
            .fontSize(11)
            .height(28)
            .borderRadius(10)
            .layoutWeight(1)
            .backgroundColor(
              this.pendingConfirmKey === `delete:${row.id}`
                ? themeStore.p.danger
                : themeStore.p.dangerBackground,
            )
            .fontColor(
              this.pendingConfirmKey === `delete:${row.id}`
                ? "#ffffff"
                : themeStore.p.danger,
            )
            .onClick(() => {
              hapticsManager.warning();
              if (preferencesStore.confirmThreadDelete && this.pendingConfirmKey !== `delete:${row.id}`) {
                this.pendingConfirmKey = `delete:${row.id}`;
                return;
              }
              this.actionMenuThreadId = "";
              this.pendingConfirmKey = "";
              this.onDeleteThread(row.id);
            })
        }
        .width("100%")
        .padding({ left: 10, right: 10, top: 4, bottom: 8 })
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
                hapticsManager.selection();
                this.onSelectEnvironment(env.environmentId);
              })
            }, (env: EnvironmentSummary) => `${env.environmentId}-${env.phase}-${env.environmentId === this.selectedEnvironmentId ? 1 : 0}`)
          }
        }
        .scrollable(ScrollDirection.Horizontal)
        .scrollBar(BarState.Off)
        .layoutWeight(1)

        // Official circular New Chat button
        Row() {
          T3Icon({ name: "message_plus", iconSize: 17, color: themeStore.p.primaryForeground })
        }
        .width(34)
        .height(34)
        .borderRadius(17)
        .justifyContent(FlexAlign.Center)
        .alignItems(VerticalAlign.Center)
        .backgroundColor(themeStore.p.primary)
        .onClick(() => {
          hapticsManager.impact();
          this.onNewChat();
        })
      }
      .width("100%")
      .padding({ left: 12, right: 12, top: 8, bottom: 6 })

      // ---- Search bar + folder grouping toggle ----
      Row({ space: 6 }) {
        Row({ space: 6 }) {
          T3Icon({ name: "search", iconSize: 15, color: themeStore.p.placeholder })
          TextInput({ placeholder: tr("Search threads", "搜索会话"), text: this.filterText })
            .fontSize(14)
            .height(36)
            .layoutWeight(1)
            .padding({ left: 0, right: 0 })
            .backgroundColor(Color.Transparent)
            .fontColor(themeStore.p.foreground)
            .placeholderColor(themeStore.p.placeholder)
            .onChange((value: string) => {
              this.filterText = value;
            })
          if (this.filterText.length > 0) {
            Row() {
              T3Icon({ name: "x", iconSize: 13, color: themeStore.p.muted })
            }
            .width(24)
            .height(24)
            .justifyContent(FlexAlign.Center)
            .alignItems(VerticalAlign.Center)
            .onClick(() => {
              hapticsManager.tap();
              this.filterText = "";
            })
          }
        }
        .height(36)
        .padding({ left: 10, right: 6 })
        .borderRadius(18)
        .layoutWeight(1)
        .backgroundColor(themeStore.p.inputBackground)
        .alignItems(VerticalAlign.Center)

        Row() {
          T3Icon({
            name: "folder",
            iconSize: 16,
            color: this.groupByProject ? themeStore.p.primary : themeStore.p.secondary,
          })
        }
        .width(36)
        .height(36)
        .borderRadius(18)
        .justifyContent(FlexAlign.Center)
        .alignItems(VerticalAlign.Center)
        .backgroundColor(this.groupByProject ? themeStore.p.groupedCard : themeStore.p.cardAlt)
        .border({
          width: 1,
          color: this.groupByProject ? themeStore.p.border : themeStore.p.borderSubtle,
        })
        .onClick(() => {
          hapticsManager.selection();
          this.groupByProject = !this.groupByProject;
        })
      }
      .width("100%")
      .padding({ left: 12, right: 12, bottom: 6 })

      // ---- Official filter pills (Active / All / Settled / Archived) ----
      Scroll() {
        Row({ space: 5 }) {
          Button(tr(`Active (${this.bucketCounts.active})`, `进行中 (${this.bucketCounts.active})`))
            .fontSize(11)
            .height(28)
            .padding({ left: 10, right: 10, top: 0, bottom: 0 })
            .borderRadius(14)
            .backgroundColor(this.bucket === "active" ? themeStore.p.primary : themeStore.p.cardAlt)
            .fontColor(this.bucket === "active" ? themeStore.p.primaryForeground : themeStore.p.muted)
            .onClick(() => {
              hapticsManager.selection();
              this.bucket = "active";
            })
          Button(tr(`All (${this.bucketCounts.all})`, `全部 (${this.bucketCounts.all})`))
            .fontSize(11)
            .height(28)
            .padding({ left: 10, right: 10, top: 0, bottom: 0 })
            .borderRadius(14)
            .backgroundColor(this.bucket === "all" ? themeStore.p.primary : themeStore.p.cardAlt)
            .fontColor(this.bucket === "all" ? themeStore.p.primaryForeground : themeStore.p.muted)
            .onClick(() => {
              hapticsManager.selection();
              this.bucket = "all";
            })
          Button(tr(`Settled (${this.bucketCounts.settled})`, `已完结 (${this.bucketCounts.settled})`))
            .fontSize(11)
            .height(28)
            .padding({ left: 10, right: 10, top: 0, bottom: 0 })
            .borderRadius(14)
            .backgroundColor(this.bucket === "settled" ? themeStore.p.primary : themeStore.p.cardAlt)
            .fontColor(this.bucket === "settled" ? themeStore.p.primaryForeground : themeStore.p.muted)
            .onClick(() => {
              hapticsManager.selection();
              this.bucket = "settled";
            })
          Button(tr(`Archived (${this.bucketCounts.archived})`, `已归档 (${this.bucketCounts.archived})`))
            .fontSize(11)
            .height(28)
            .padding({ left: 10, right: 10, top: 0, bottom: 0 })
            .borderRadius(14)
            .backgroundColor(this.bucket === "archived" ? themeStore.p.primary : themeStore.p.cardAlt)
            .fontColor(this.bucket === "archived" ? themeStore.p.primaryForeground : themeStore.p.muted)
            .onClick(() => {
              hapticsManager.selection();
              this.bucket = "archived";
            })
        }
      }
      .scrollable(ScrollDirection.Horizontal)
      .scrollBar(BarState.Off)
      .width("100%")
      .padding({ left: 12, right: 12, bottom: 8 })

      Divider().color(themeStore.p.borderSubtle)

      // ---- Pull-to-refresh Threads list (with native swipeAction on every thread row) ----
      if (this.filteredThreadsList.length === 0) {
        Column({ space: 10 }) {
          T3Icon({ name: "messages", iconSize: 32, color: themeStore.p.tertiary })
          Text(
            this.selectedEnvironmentId.length === 0
              ? tr("No environment selected", "尚未选择连接环境")
              : this.threads.length === 0
                ? tr("No threads yet", "暂无会话")
                : tr("No matching threads", "未找到匹配的会话"),
          )
            .fontSize(15)
            .fontWeight(FontWeight.Medium)
            .fontColor(themeStore.p.muted)
          if (this.selectedEnvironmentId.length > 0) {
            Button(tr("New Chat", "新建对话"))
              .fontSize(14)
              .height(38)
              .borderRadius(19)
              .padding({ left: 18, right: 18 })
              .backgroundColor(themeStore.p.primary)
              .fontColor(themeStore.p.primaryForeground)
              .onClick(() => {
                hapticsManager.impact();
                this.onNewChat();
              })
          } else {
            Button(tr("Connect Computer", "连接开发主机"))
              .fontSize(14)
              .height(38)
              .borderRadius(19)
              .padding({ left: 18, right: 18 })
              .backgroundColor(themeStore.p.primary)
              .fontColor(themeStore.p.primaryForeground)
              .onClick(() => {
                hapticsManager.impact();
                this.onAddEnvironment();
              })
          }
        }
        .width("100%")
        .layoutWeight(1)
        .justifyContent(FlexAlign.Center)
        .alignItems(HorizontalAlign.Center)
        .padding(24)
      } else {
        Refresh({ refreshing: this.refreshing }) {
          List({ space: 2 }) {
            ForEach(
              this.flatEntries,
              (entry: FlatListEntry) => {
                if (entry.kind === "working_header") {
                  ListItem() {
                    Row({ space: 6 }) {
                      Column()
                        .width(7)
                        .height(7)
                        .borderRadius(4)
                        .backgroundColor(themeStore.p.working)
                      Text(entry.title)
                        .fontSize(11)
                        .fontWeight(FontWeight.Bold)
                        .letterSpacing(0.6)
                        .fontColor(themeStore.p.working)
                        .layoutWeight(1)
                      Text(`${entry.count}`)
                        .fontSize(11)
                        .fontColor(themeStore.p.tertiary)
                    }
                    .width("100%")
                    .padding({ left: 12, right: 12, top: 8, bottom: 4 })
                  }
                } else if (entry.kind === "project_header") {
                  ListItem() {
                    Row({ space: 8 }) {
                      T3Icon({
                        name: this.isProjectCollapsed(entry.projectId) ? "chevron_right" : "chevron_down",
                        iconSize: 12,
                        color: themeStore.p.tertiary,
                      })
                      Column() {
                        Text(entry.monogramInitial)
                          .fontSize(11)
                          .fontWeight(FontWeight.Bold)
                          .fontColor(entry.monogramFg)
                      }
                      .width(22)
                      .height(22)
                      .borderRadius(6)
                      .backgroundColor(entry.monogramBg)
                      .justifyContent(FlexAlign.Center)
                      .alignItems(HorizontalAlign.Center)

                      Text(entry.title)
                        .fontSize(13)
                        .fontWeight(FontWeight.Bold)
                        .fontColor(themeStore.p.secondary)
                        .maxLines(1)
                        .textOverflow({ overflow: TextOverflow.Ellipsis })
                        .layoutWeight(1)

                      Text(`${entry.count}`)
                        .fontSize(11)
                        .fontColor(themeStore.p.tertiary)

                      Row() {
                        T3Icon({ name: "plus", iconSize: 14, color: themeStore.p.muted })
                      }
                      .width(26)
                      .height(24)
                      .borderRadius(8)
                      .justifyContent(FlexAlign.Center)
                      .alignItems(VerticalAlign.Center)
                      .onClick(() => {
                        hapticsManager.impact();
                        this.onNewChat(entry.projectId.length > 0 ? entry.projectId : undefined);
                      })
                    }
                    .width("100%")
                    .alignItems(VerticalAlign.Center)
                    .padding({ left: 8, right: 6, top: 10, bottom: 4 })
                    .onClick(() => {
                      this.toggleProject(entry.projectId);
                    })
                  }
                } else if (entry.thread !== null) {
                  ListItem() {
                    this.threadItemRow(entry.thread, entry.showMonogram, entry.indented)
                  }
                  .swipeAction({
                    start: () => {
                      if (entry.thread !== null) {
                        this.swipeStartActions(entry.thread);
                      }
                    },
                    end: () => {
                      if (entry.thread !== null) {
                        this.swipeEndActions(entry.thread);
                      }
                    },
                    edgeEffect: SwipeEdgeEffect.Spring,
                  })
                }
              },
              (entry: FlatListEntry) => this.entryCacheKey(entry),
            )
          }
          .cachedCount(8)
          .width("100%")
          .height("100%")
          .padding({
            left: 8,
            right: 8,
            top: 4,
            bottom: 12 + (breakpointStore.isCompact ? 0 : breakpointStore.bottomInsetVp),
          })
          .edgeEffect(EdgeEffect.Spring)
        }
        .layoutWeight(1)
        .width("100%")
        .onRefreshing(() => {
          this.triggerRefresh();
        })
      }

      if (this.status === "cached" || this.status === "synchronizing") {
        Row({ space: 6 }) {
          T3Icon({ name: "circle_dashed", iconSize: 12, color: themeStore.p.tertiary })
          Text(tr("Syncing…", "正在同步…"))
            .fontSize(11)
            .fontColor(themeStore.p.tertiary)
        }
        .padding({ left: 14, right: 14, top: 4, bottom: 6 })
        .width("100%")
      }
    }
    .width("100%")
    .height("100%")
    .backgroundColor(themeStore.p.drawer)
  }
}
