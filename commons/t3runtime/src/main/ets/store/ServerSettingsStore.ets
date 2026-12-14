/**
 * Reactive store for Live Server Settings, Providers, MCP Tools, Projects, Scheduled Tasks,
 * Archived Threads, Client Cache Storage, and Diagnostics.
 */

import {
  T3Runtime,
  type ArchivedThreadView,
  type CreateScheduledTaskInput,
  type Disposer,
  type ProjectUpdateInput,
  type ScheduledTaskView,
  type ServerSettingsView,
} from "../../js/t3runtime.js";
import { tr } from "./I18n.ets";

@ObservedV2
export class ServerSettingsStore {
  @Trace settings: ServerSettingsView | null = null;
  @Trace scheduledTasks: ScheduledTaskView[] = [];
  @Trace archivedThreads: ArchivedThreadView[] = [];
  @Trace cacheSizeBytes: number = 0;
  @Trace diagnosticsReport: string = "";
  @Trace loading: boolean = false;
  @Trace saving: boolean = false;
  @Trace error: string = "";
  @Trace statusMessage: string = "";
  @Trace environmentId: string = "";

  private runtime: T3Runtime | null = null;
  private tasksDisposer: Disposer | null = null;

  /**
   * Passively register the active environment without firing startup RPCs, WS streams,
   * or filesystem cache scans. Settings, scheduled tasks, and diagnostics load lazily
   * only when the user visits the corresponding Settings sub-page.
   */
  bind(runtime: T3Runtime, environmentId: string): void {
    if (this.runtime === runtime && this.environmentId === environmentId) {
      return;
    }
    this.stopScheduledTasksWatch();
    this.runtime = runtime;
    this.environmentId = environmentId;
    this.settings = null;
    this.scheduledTasks = [];
    this.archivedThreads = [];
    this.error = "";
    this.statusMessage = "";
  }

  /** Start the scheduled-tasks WS subscription ONLY while the Scheduled Tasks page is visible. */
  ensureScheduledTasksWatch(): void {
    if (this.runtime === null || this.environmentId.length === 0 || this.tasksDisposer !== null) {
      return;
    }
    const envId = this.environmentId;
    this.tasksDisposer = this.runtime.watchScheduledTasks(
      envId,
      (tasks: readonly ScheduledTaskView[]) => {
        if (this.environmentId !== envId) {
          return;
        }
        const next: ScheduledTaskView[] = [];
        for (let i = 0; i < tasks.length; i++) {
          next.push(tasks[i]);
        }
        this.scheduledTasks = next;
      },
    );
  }

  /** Dispose the scheduled-tasks WS subscription when leaving the page or backgrounding. */
  stopScheduledTasksWatch(): void {
    if (this.tasksDisposer !== null) {
      this.tasksDisposer();
      this.tasksDisposer = null;
    }
  }

  unbind(): void {
    this.stopScheduledTasksWatch();
    this.runtime = null;
    this.environmentId = "";
    this.settings = null;
    this.scheduledTasks = [];
    this.archivedThreads = [];
    this.error = "";
    this.statusMessage = "";
  }

  refreshSettings(): void {
    if (this.runtime === null || this.environmentId.length === 0) {
      return;
    }
    const envId = this.environmentId;
    this.loading = true;
    this.error = "";
    this.runtime
      .getServerSettings(envId)
      .then((view: ServerSettingsView) => {
        if (this.environmentId === envId) {
          this.settings = view;
        }
      })
      .catch((err: Error) => {
        if (this.environmentId === envId) {
          this.error = err instanceof Error ? err.message : String(err);
        }
      })
      .finally(() => {
        if (this.environmentId === envId) {
          this.loading = false;
        }
      });
  }

  patch(patchObj: Record<string, Object | null | boolean | number | string>): void {
    if (this.runtime === null || this.environmentId.length === 0) {
      return;
    }
    const envId = this.environmentId;
    this.saving = true;
    this.error = "";
    this.statusMessage = "";
    this.runtime
      .updateServerSettings(envId, patchObj)
      .then((next: ServerSettingsView) => {
        if (this.environmentId === envId) {
          this.settings = next;
          this.statusMessage = tr("Saved to server", "已保存至服务端");
        }
      })
      .catch((err: Error) => {
        if (this.environmentId === envId) {
          this.error = err instanceof Error ? err.message : String(err);
        }
      })
      .finally(() => {
        if (this.environmentId === envId) {
          this.saving = false;
        }
      });
  }

  refreshProviders(): void {
    if (this.runtime === null || this.environmentId.length === 0) {
      return;
    }
    this.saving = true;
    this.error = "";
    this.runtime
      .refreshServerProviders(this.environmentId)
      .then((next: ServerSettingsView) => {
        this.settings = next;
        this.statusMessage = tr("Providers refreshed", "提供商状态已刷新");
      })
      .catch((err: Error) => {
        this.error = err instanceof Error ? err.message : String(err);
      })
      .finally(() => {
        this.saving = false;
      });
  }

  startProviderAuth(instanceId: string): void {
    if (this.runtime === null || this.environmentId.length === 0) {
      return;
    }
    this.saving = true;
    this.error = "";
    this.runtime
      .startProviderAuth(this.environmentId, instanceId)
      .then((msg: string) => {
        this.statusMessage = msg;
        this.refreshSettings();
      })
      .catch((err: Error) => {
        this.error = err instanceof Error ? err.message : String(err);
      })
      .finally(() => {
        this.saving = false;
      });
  }

  logoutProviderAuth(instanceId: string): void {
    if (this.runtime === null || this.environmentId.length === 0) {
      return;
    }
    this.saving = true;
    this.error = "";
    this.runtime
      .logoutProviderAuth(this.environmentId, instanceId)
      .then(() => {
        this.statusMessage = tr("Signed out provider", "已退出该提供商账号");
        this.refreshSettings();
      })
      .catch((err: Error) => {
        this.error = err instanceof Error ? err.message : String(err);
      })
      .finally(() => {
        this.saving = false;
      });
  }

  toggleAgentMcpServer(name: string, off: boolean): void {
    const patchObj: Record<string, Object | null | boolean | number | string> = {};
    const inner: Record<string, Object> = {};
    inner["name"] = name;
    inner["off"] = off;
    patchObj["setAgentMcpServerOff"] = inner;
    this.patch(patchObj);
  }

  updateProject(projectId: string, input: ProjectUpdateInput): void {
    if (this.runtime === null || this.environmentId.length === 0) {
      return;
    }
    this.saving = true;
    this.error = "";
    this.runtime
      .updateProject(this.environmentId, projectId, input)
      .then(() => {
        this.statusMessage = tr("Project updated", "项目已更新");
      })
      .catch((err: Error) => {
        this.error = err instanceof Error ? err.message : String(err);
      })
      .finally(() => {
        this.saving = false;
      });
  }

  deleteProject(projectId: string): void {
    if (this.runtime === null || this.environmentId.length === 0) {
      return;
    }
    this.saving = true;
    this.error = "";
    this.runtime
      .deleteProject(this.environmentId, projectId)
      .then(() => {
        this.statusMessage = tr("Project removed", "项目已移除");
      })
      .catch((err: Error) => {
        this.error = err instanceof Error ? err.message : String(err);
      })
      .finally(() => {
        this.saving = false;
      });
  }

  createProject(title: string, workspaceRoot: string): void {
    if (this.runtime === null || this.environmentId.length === 0) {
      return;
    }
    this.saving = true;
    this.error = "";
    this.runtime
      .createProject(this.environmentId, title.trim(), workspaceRoot.trim())
      .then(() => {
        this.statusMessage = tr("Project added", "项目已添加");
      })
      .catch((err: Error) => {
        this.error = err instanceof Error ? err.message : String(err);
      })
      .finally(() => {
        this.saving = false;
      });
  }

  setTaskEnabled(taskId: string, enabled: boolean): void {
    if (this.runtime === null || this.environmentId.length === 0) return;
    this.runtime.setScheduledTaskEnabled(this.environmentId, taskId, enabled).catch((err: Error) => {
      this.error = err instanceof Error ? err.message : String(err);
    });
  }

  runTaskNow(taskId: string): void {
    if (this.runtime === null || this.environmentId.length === 0) return;
    this.runtime
      .runScheduledTaskNow(this.environmentId, taskId)
      .then(() => {
        this.statusMessage = tr("Task triggered", "已立即触发任务");
      })
      .catch((err: Error) => {
        this.error = err instanceof Error ? err.message : String(err);
      });
  }

  deleteTask(taskId: string): void {
    if (this.runtime === null || this.environmentId.length === 0) return;
    this.runtime.deleteScheduledTask(this.environmentId, taskId).catch((err: Error) => {
      this.error = err instanceof Error ? err.message : String(err);
    });
  }

  createTask(input: CreateScheduledTaskInput): void {
    if (this.runtime === null || this.environmentId.length === 0) return;
    this.saving = true;
    this.error = "";
    this.runtime
      .createScheduledTask(this.environmentId, input)
      .then(() => {
        this.statusMessage = tr("Scheduled task created", "定时任务已创建");
      })
      .catch((err: Error) => {
        this.error = err instanceof Error ? err.message : String(err);
      })
      .finally(() => {
        this.saving = false;
      });
  }

  refreshArchivedThreads(): void {
    if (this.runtime === null || this.environmentId.length === 0) {
      this.archivedThreads = [];
      return;
    }
    this.loading = true;
    this.error = "";
    this.runtime
      .listArchivedThreads(this.environmentId)
      .then((list: ArchivedThreadView[]) => {
        this.archivedThreads = list;
      })
      .catch((err: Error) => {
        this.error = err instanceof Error ? err.message : String(err);
      })
      .finally(() => {
        this.loading = false;
      });
  }

  unarchiveThread(threadId: string): void {
    if (this.runtime === null || this.environmentId.length === 0) return;
    this.runtime
      .unarchiveThread(this.environmentId, threadId)
      .then(() => {
        this.refreshArchivedThreads();
      })
      .catch((err: Error) => {
        this.error = err instanceof Error ? err.message : String(err);
      });
  }

  deleteArchivedThread(threadId: string): void {
    if (this.runtime === null || this.environmentId.length === 0) return;
    this.runtime
      .deleteThread(this.environmentId, threadId)
      .then(() => {
        this.refreshArchivedThreads();
      })
      .catch((err: Error) => {
        this.error = err instanceof Error ? err.message : String(err);
      });
  }

  refreshCacheAndDiagnostics(): void {
    if (this.runtime === null) return;
    this.runtime
      .getCacheSizeBytes("")
      .then((bytes: number) => {
        this.cacheSizeBytes = bytes;
      })
      .catch(() => undefined);
    this.runtime
      .getDiagnosticsReport()
      .then((report: string) => {
        this.diagnosticsReport = report;
      })
      .catch(() => undefined);
  }

  clearCache(): void {
    if (this.runtime === null) return;
    this.saving = true;
    this.runtime
      .clearCacheFiles("")
      .then(() => {
        this.statusMessage = tr("Local cache cleared", "本地缓存已清理");
        this.refreshCacheAndDiagnostics();
      })
      .catch((err: Error) => {
        this.error = err instanceof Error ? err.message : String(err);
      })
      .finally(() => {
        this.saving = false;
      });
  }

  copyDiagnostics(): void {
    if (this.runtime === null || this.diagnosticsReport.length === 0) return;
    this.runtime
      .copyToClipboard(this.diagnosticsReport)
      .then(() => {
        this.statusMessage = tr("Diagnostics copied to clipboard", "诊断报告已复制到剪贴板");
      })
      .catch(() => undefined);
  }
}
