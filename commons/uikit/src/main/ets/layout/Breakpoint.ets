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

@ObservedV2
export class BreakpointStore {
  @Trace breakpoint: Breakpoint = "compact";
  @Trace widthVp: number = 0;

  /** Call from the window-size breakpoint listener (entry ability or root page). */
  update(widthVp: number): void {
    this.widthVp = widthVp;
    this.breakpoint = breakpointForWidth(widthVp);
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
