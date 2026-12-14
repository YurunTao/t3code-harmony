/**
 * WorkspaceShell — the one-development-multidevice layout host.
 *
 * Breakpoints (aligned with docs/internals/11_mobile-layout.md):
 *   - compact  (< 600vp, phone):    shows `sidebar` as root until `showContentInCompact` is true,
 *                                   then transitions to `content`; inspector is shown via sheet/overlay.
 *   - medium   (600–840vp, fold):   `sidebar` (280vp) + `content`; inspector via sheet/overlay.
 *   - expanded (>= 840vp, tablet/2in1): `sidebar` (300vp) + `content` + `inspector` (340vp).
 */

import { breakpointStore } from "./Breakpoint.ets";

const SIDEBAR_WIDTH_VP: number = 328;
const SIDEBAR_WIDTH_MEDIUM_VP: number = 288;
const INSPECTOR_WIDTH_VP: number = 356;

@ComponentV2
export struct WorkspaceShell {
  /** Navigation / session-list rail. */
  @BuilderParam sidebar: () => void;
  /** Primary pane (thread timeline, pairing screen, …). */
  @BuilderParam content: () => void;
  /** Right-hand inspector (diff, git, files, terminal, preview). */
  @BuilderParam inspector: () => void;
  /** On compact screens (<600vp), true switches from sidebar list to detail content. */
  @Param showContentInCompact: boolean = false;
  /** On compact/medium screens, true presents the inspector pane full-width over content. */
  @Param showInspectorOverlay: boolean = false;
  /** Theme-matched vertical pane divider color. */
  @Param dividerColor: ResourceColor = "#1F808080";

  private sidebarWidth(): number {
    return breakpointStore.isExpanded ? SIDEBAR_WIDTH_VP : SIDEBAR_WIDTH_MEDIUM_VP;
  }

  build() {
    Row() {
      if (breakpointStore.isCompact) {
        if (this.showInspectorOverlay) {
          Column() {
            this.inspector();
          }
          .width("100%")
          .height("100%")
        } else if (this.showContentInCompact) {
          Column() {
            this.content();
          }
          .width("100%")
          .height("100%")
        } else {
          Column() {
            this.sidebar();
          }
          .width("100%")
          .height("100%")
        }
      } else {
        Column() {
          this.sidebar();
        }
        .width(this.sidebarWidth())
        .height("100%")

        Divider().vertical(true).height("100%").color(this.dividerColor)

        if (breakpointStore.isMedium && this.showInspectorOverlay) {
          Column() {
            this.inspector();
          }
          .layoutWeight(1)
          .height("100%")
        } else {
          Column() {
            this.content();
          }
          .layoutWeight(1)
          .height("100%")
        }

        if (breakpointStore.isExpanded) {
          Divider().vertical(true).height("100%").color(this.dividerColor)

          Column() {
            this.inspector();
          }
          .width(INSPECTOR_WIDTH_VP)
          .height("100%")
        }
      }
    }
    .width("100%")
    .height("100%")
    .padding({ left: breakpointStore.leftInsetVp, right: breakpointStore.rightInsetVp })
    .alignItems(VerticalAlign.Top)
  }
}
