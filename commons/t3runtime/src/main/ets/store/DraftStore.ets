/**
 * Persistent per-thread Composer draft store.
 *
 * Preserves unsent text per `threadId` across page switches, tab switches, thread switches,
 * and app restarts (debounced async write to `composer_drafts.json`, capped at 60 entries).
 */

import { T3Runtime } from "../../js/t3runtime.js";

const MAX_DRAFTS: number = 60;
const PERSIST_DEBOUNCE_MS: number = 350;

@ObservedV2
export class ComposerDraftStore {
  @Trace revision: number = 0;

  private drafts: Map<string, string> = new Map<string, string>();
  private runtime: T3Runtime | null = null;
  private persistTimer: number = -1;

  bind(runtime: T3Runtime): void {
    this.runtime = runtime;
    runtime
      .loadComposerDraftsJson()
      .then((raw: string | null) => {
        if (raw === null || raw.length === 0) {
          return;
        }
        try {
          const parsed = JSON.parse(raw) as Record<string, Object>;
          if (parsed !== null && typeof parsed === "object") {
            const keys = Object.keys(parsed);
            for (let i = 0; i < keys.length; i++) {
              const k = keys[i];
              const v = parsed[k];
              if (typeof v === "string" && v.length > 0 && !this.drafts.has(k)) {
                this.drafts.set(k, v);
              }
            }
            this.revision += 1;
          }
        } catch {
          // Ignore malformed cache file.
        }
      })
      .catch(() => undefined);
  }

  getDraft(threadId: string): string {
    if (threadId.length === 0) {
      return "";
    }
    return this.drafts.get(threadId) ?? "";
  }

  setDraft(threadId: string, text: string): void {
    if (threadId.length === 0) {
      return;
    }
    const prev = this.drafts.get(threadId) ?? "";
    if (prev === text) {
      return;
    }
    if (text.length === 0) {
      this.drafts.delete(threadId);
    } else {
      // Refresh LRU insertion order
      this.drafts.delete(threadId);
      this.drafts.set(threadId, text);
      if (this.drafts.size > MAX_DRAFTS) {
        const oldest = this.drafts.keys().next().value as string | undefined;
        if (oldest !== undefined) {
          this.drafts.delete(oldest);
        }
      }
    }
    this.revision += 1;
    this.schedulePersist();
  }

  clearDraft(threadId: string): void {
    this.setDraft(threadId, "");
  }

  private schedulePersist(): void {
    if (this.runtime === null) {
      return;
    }
    if (this.persistTimer !== -1) {
      clearTimeout(this.persistTimer);
    }
    this.persistTimer = setTimeout(() => {
      this.persistTimer = -1;
      this.flushNow();
    }, PERSIST_DEBOUNCE_MS);
  }

  flushNow(): void {
    if (this.runtime === null) {
      return;
    }
    const obj: Record<string, string> = {};
    this.drafts.forEach((value: string, key: string) => {
      if (value.length > 0) {
        obj[key] = value;
      }
    });
    this.runtime.saveComposerDraftsJson(JSON.stringify(obj)).catch(() => undefined);
  }
}

export const composerDraftStore: ComposerDraftStore = new ComposerDraftStore();
