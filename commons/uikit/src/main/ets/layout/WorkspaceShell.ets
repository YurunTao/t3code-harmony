/**
 * WorkspaceShell — the one-development-multidevice layout host.
 *
 * Breakpoints (aligned with docs/internals/11_mobile-layout.md):
 *   - compact  (< 600vp, phone):    keeps `sidebar` mounted in a Stack to preserve exact scroll position;
 *                                   pushes `content` and `inspector` with smooth native slide transitions.
 *   - medium   (600–840vp, fold):   `sidebar` (288vp) + `content`; inspector slides over content.
 *   - expanded (>= 840vp, tablet/2in1): `sidebar` (328vp) + `content` + `inspector` (356vp).
 */

import { breakpointStore } from "./Breakpoint.ets";

const SIDEBAR_WIDTH_VP: number = 328;
const SIDEBAR_WIDTH_MEDIUM_VP: number = 288;
const INSPECTOR_WIDTH_VP: number = 356;

function slideRightTransition(): TransitionEffect {
  return TransitionEffect.move(TransitionEdge.END)
    .combine(TransitionEffect.OPACITY)
    .animation({ duration: 220, curve: Curve.FastOutSlowIn });
}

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
  /** On medium/expanded screens (>=600vp), toggles the left sidebar column smoothly. */
  @Param sidebarOpen: boolean = true;
  /** On expanded screens (>=840vp), toggles the right inspector column smoothly. */
  @Param inspectorOpen: boolean = true;
  /** Theme-matched vertical pane divider color. */
  @Param dividerColor: ResourceColor = "#1F808080";

  private sidebarWidth(): number {
    return breakpointStore.isExpanded ? SIDEBAR_WIDTH_VP : SIDEBAR_WIDTH_MEDIUM_VP;
  }

  build() {
    Row() {
      if (breakpointStore.isCompact) {
        // Stack keeps `sidebar` alive underneath so thread-list scroll position & filters are preserved!
        Stack() {
          Column() {
            this.sidebar();
          }
          .width("100%")
          .height("100%")
          .visibility(this.showContentInCompact || this.showInspectorOverlay ? Visibility.Hidden : Visibility.Visible)

          if (this.showContentInCompact) {
            Column() {
              this.content();
            }
            .width("100%")
            .height("100%")
            .visibility(this.showInspectorOverlay ? Visibility.Hidden : Visibility.Visible)
            .transition(slideRightTransition())
          }

          if (this.showInspectorOverlay) {
            Column() {
              this.inspector();
            }
            .width("100%")
            .height("100%")
            .transition(slideRightTransition())
          }
        }
        .width("100%")
        .height("100%")
        .clip(true)
      } else {
        // Keep left sidebar mounted at width 0 when collapsed so scroll offset & filters survive
        // and the collapse/expand animates smoothly.
        Column() {
          Column() {
            this.sidebar();
          }
          .width(this.sidebarWidth())
          .height("100%")
        }
        .width(this.sidebarOpen ? this.sidebarWidth() : 0)
        .height("100%")
        .alignItems(HorizontalAlign.End)
        .opacity(this.sidebarOpen ? 1 : 0)
        .clip(true)
        .hitTestBehavior(this.sidebarOpen ? HitTestMode.Default : HitTestMode.None)
        .animation({ duration: 220, curve: Curve.FastOutSlowIn })

        if (this.sidebarOpen) {
          Divider().vertical(true).height("100%").color(this.dividerColor)
        }

        if (breakpointStore.isMedium) {
          Stack() {
            Column() {
              this.content();
            }
            .width("100%")
            .height("100%")
            .visibility(this.showInspectorOverlay ? Visibility.Hidden : Visibility.Visible)

            if (this.showInspectorOverlay) {
              Column() {
                this.inspector();
              }
              .width("100%")
              .height("100%")
              .transition(slideRightTransition())
            }
          }
          .layoutWeight(1)
          .height("100%")
          .clip(true)
        } else {
          Column() {
            this.content();
          }
          .layoutWeight(1)
          .height("100%")
        }

        if (breakpointStore.isExpanded) {
          if (this.inspectorOpen) {
            Divider().vertical(true).height("100%").color(this.dividerColor)
          }

          Column() {
            Column() {
              this.inspector();
            }
            .width(INSPECTOR_WIDTH_VP)
            .height("100%")
          }
          .width(this.inspectorOpen ? INSPECTOR_WIDTH_VP : 0)
          .height("100%")
          .alignItems(HorizontalAlign.Start)
          .opacity(this.inspectorOpen ? 1 : 0)
          .clip(true)
          .hitTestBehavior(this.inspectorOpen ? HitTestMode.Default : HitTestMode.None)
          .animation({ duration: 220, curve: Curve.FastOutSlowIn })
        }
      }
    }
    .width("100%")
    .height("100%")
    .padding({ left: breakpointStore.leftInsetVp, right: breakpointStore.rightInsetVp })
    .alignItems(VerticalAlign.Top)
  }
}
