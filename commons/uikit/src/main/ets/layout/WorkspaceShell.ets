/**
 * WorkspaceShell — the plan's one-development-multidevice layout host.
 *
 * Feature pages declare their roles (sidebar / content / inspector) as builders; this component arranges
 * them by breakpoint:
 *   - compact  (< 600vp):  single column; the sidebar is presented by the caller (stack/sheet), not here.
 *   - medium   (600–840):  sidebar (280vp) + content.
 *   - expanded (>= 840vp): sidebar (320vp) + content + inspector (320vp).
 *
 * It reads `breakpointStore` (an `@ObservedV2` singleton), so it re-lays-out when the window resizes.
 * NOTE: deep ArkUI V2 builder/observation specifics are a Gate 0 refinement item — the structure and
 * breakpoint contract here are what matter; exact reactivity wiring may need on-device adjustment.
 */

import { breakpointStore } from "./Breakpoint.ets";

const SIDEBAR_WIDTH_VP: number = 320;
const SIDEBAR_WIDTH_MEDIUM_VP: number = 280;
const INSPECTOR_WIDTH_VP: number = 320;

@ComponentV2
export struct WorkspaceShell {
  /** Navigation / session-list rail. Required. */
  @BuilderParam sidebar: () => void;
  /** The primary pane (thread timeline, settings, …). Required. */
  @BuilderParam content: () => void;
  /** Optional right-hand inspector (diff, git, PR). Pass an empty builder when unused. */
  @BuilderParam inspector: () => void;

  private sidebarWidth(): number {
    return breakpointStore.isExpanded ? SIDEBAR_WIDTH_VP : SIDEBAR_WIDTH_MEDIUM_VP;
  }

  build() {
    Row() {
      if (!breakpointStore.isCompact) {
        Column() {
          this.sidebar();
        }
        .width(this.sidebarWidth())
        .height("100%")
      }

      Column() {
        this.content();
      }
      .layoutWeight(1)
      .height("100%")

      if (breakpointStore.isExpanded) {
        Column() {
          this.inspector();
        }
        .width(INSPECTOR_WIDTH_VP)
        .height("100%")
      }
    }
    .width("100%")
    .height("100%")
    .alignItems(VerticalAlign.Top)
  }
}
