/**
 * Responsive breakpoints — the plan's one-development-multidevice core.
 *
 * Window width in vp maps to a breakpoint; `WorkspaceShell` and feature pages read `breakpointStore`
 * to decide single-column (phone), split (foldable/landscape), or three-column (tablet/2in1) layout.
 * Thresholds follow the plan: compact < 600vp, medium 600–840vp, expanded >= 840vp.
 */

export type Breakpoint = "compact" | "medium" | "expanded";

export const COMPACT_MAX_VP = 600;
export const MEDIUM_MAX_VP = 840;

export function breakpointForWidth(widthVp: number): Breakpoint {
  if (widthVp < COMPACT_MAX_VP) {
    return "compact";
  }
  if (widthVp < MEDIUM_MAX_VP) {
    return "medium";
  }
  return "expanded";
}

export type SystemBarSyncHandler = (isDark: boolean, bgColor: string) => void;

@ObservedV2
export class BreakpointStore {
  @Trace breakpoint: Breakpoint = "compact";
  @Trace widthVp: number = 0;
  @Trace topInsetVp: number = 0;
  @Trace bottomInsetVp: number = 0;
  @Trace leftInsetVp: number = 0;
  @Trace rightInsetVp: number = 0;
  @Trace keyboardVisible: boolean = false;

  private systemBarHandler: SystemBarSyncHandler | null = null;
  private lastSystemBarKey: string = "";
  private lastSystemBarDark: boolean = true;
  private lastSystemBarBg: string = "#000000";
  private hasPendingSystemBar: boolean = false;

  /** Call from the window-size breakpoint listener (entry ability or root page). */
  update(widthVp: number): void {
    this.widthVp = widthVp;
    this.breakpoint = breakpointForWidth(widthVp);
  }

  /** Update immersive safe-area avoid insets in vp (status bar, cutout, gesture indicator bar). */
  updateSafeArea(
    topVp: number,
    bottomVp: number,
    leftVp: number,
    rightVp: number,
    keyboardVisible: boolean = false,
  ): void {
    const t = Math.max(0, Math.round(topVp));
    const b = Math.max(0, Math.round(bottomVp));
    const l = Math.max(0, Math.round(leftVp));
    const r = Math.max(0, Math.round(rightVp));
    if (this.topInsetVp !== t) {
      this.topInsetVp = t;
    }
    if (this.bottomInsetVp !== b) {
      this.bottomInsetVp = b;
    }
    if (this.leftInsetVp !== l) {
      this.leftInsetVp = l;
    }
    if (this.rightInsetVp !== r) {
      this.rightInsetVp = r;
    }
    if (this.keyboardVisible !== keyboardVisible) {
      this.keyboardVisible = keyboardVisible;
    }
  }

  /** Bottom inset for keyboard-avoiding inputs (collapses to 0 while virtual keyboard is shown). */
  get inputBottomInsetVp(): number {
    return this.keyboardVisible ? 0 : this.bottomInsetVp;
  }

  /** Registered once by `EntryAbility` to update native status/navigation bar icon colors & window bg. */
  registerSystemBarHandler(handler: SystemBarSyncHandler | null): void {
    this.systemBarHandler = handler;
    this.lastSystemBarKey = "";
    if (handler !== null && this.hasPendingSystemBar) {
      this.syncSystemBar(this.lastSystemBarDark, this.lastSystemBarBg);
    }
  }

  /** Sync native system bar contrast & window background with the active screen/theme. */
  syncSystemBar(isDark: boolean, bgColor: string): void {
    this.lastSystemBarDark = isDark;
    this.lastSystemBarBg = bgColor;
    this.hasPendingSystemBar = true;
    const key = `${isDark ? "d" : "l"}|${bgColor}`;
    if (key === this.lastSystemBarKey) {
      return;
    }
    this.lastSystemBarKey = key;
    if (this.systemBarHandler !== null) {
      this.systemBarHandler(isDark, bgColor);
    }
  }

  get isCompact(): boolean {
    return this.breakpoint === "compact";
  }

  get isMedium(): boolean {
    return this.breakpoint === "medium";
  }

  get isExpanded(): boolean {
    return this.breakpoint === "expanded";
  }
}

export const breakpointStore: BreakpointStore = new BreakpointStore();
