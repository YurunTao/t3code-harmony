/**
 * Foreground/background state singleton.
 *
 * The ArkTS VM exposes no portable "app state" event to a plain JS bundle, so `EntryAbility` drives this
 * singleton from its `onForeground` / `onBackground` lifecycle callbacks and `HarmonyNativeHost` reads and
 * subscribes to it. This keeps the state source certain (UIAbility lifecycle) instead of relying on a
 * context-level application-state API whose shape varies across OS versions.
 */

type AppStateListener = (state: "active" | "background") => void;

class AppStateManagerClass {
  private state: "active" | "background" = "active";
  private listeners: AppStateListener[] = [];

  current(): "active" | "background" {
    return this.state;
  }

  set(next: "active" | "background"): void {
    if (this.state === next) {
      return;
    }
    this.state = next;
    for (const listener of this.listeners) {
      listener(next);
    }
  }

  subscribe(listener: AppStateListener): () => void {
    this.listeners.push(listener);
    return (): void => {
      const index = this.listeners.indexOf(listener);
      if (index >= 0) {
        this.listeners.splice(index, 1);
      }
    };
  }
}

export const AppStateManager = new AppStateManagerClass();
