/**
 * Official T3 Code vector icon component (`apps/mobile-nitro/src/ui/Icon.tsx` parity).
 *
 * Uses the exact Tabler SVGs from `apps/mobile-nitro/src/ui/icons/` packaged in `AppScope/resources/base/media/`.
 *  - Stroke SVGs are tinted via cached `drawing.ColorFilter.createBlendModeColorFilter(..., SRC_IN)`
 *    (supported since API 12 for stroke-based SVGs).
 *  - Filled SVGs (`stop_filled`, `star_filled`) are tinted via `.fillColor(...)`.
 */

import { common2D, drawing } from "@kit.ArkGraphics2D";

export type T3IconName =
  | "messages"
  | "git_pr"
  | "circle_dot"
  | "chart_bar"
  | "settings"
  | "arrow_left"
  | "arrow_up"
  | "arrow_down"
  | "sidebar_left"
  | "sidebar_right"
  | "plus"
  | "message_plus"
  | "refresh"
  | "dots"
  | "cloud"
  | "search"
  | "folder"
  | "x"
  | "chevron_down"
  | "chevron_right"
  | "chevron_up"
  | "check"
  | "circle_check"
  | "circle_dashed"
  | "alert_circle"
  | "shield_question"
  | "message_question"
  | "mic"
  | "stop_filled"
  | "copy"
  | "edit"
  | "pin"
  | "pin_off"
  | "archive"
  | "trash"
  | "paperclip"
  | "photo"
  | "brain"
  | "terminal"
  | "eye"
  | "world"
  | "robot"
  | "tool"
  | "git_branch"
  | "git_diff"
  | "file_text"
  | "bolt"
  | "clock"
  | "star"
  | "star_filled"
  | "eye_off"
  | "circle";

const FILLED_ICONS: ReadonlySet<string> = new Set<string>([
  "stop_filled",
  "star_filled",
]);

function iconResource(name: T3IconName): Resource {
  switch (name) {
    case "messages": return $r("app.media.ic_messages");
    case "git_pr": return $r("app.media.ic_git_pr");
    case "circle_dot": return $r("app.media.ic_circle_dot");
    case "chart_bar": return $r("app.media.ic_chart_bar");
    case "settings": return $r("app.media.ic_settings");
    case "arrow_left": return $r("app.media.ic_arrow_left");
    case "arrow_up": return $r("app.media.ic_arrow_up");
    case "arrow_down": return $r("app.media.ic_arrow_down");
    case "sidebar_left": return $r("app.media.ic_sidebar_left");
    case "sidebar_right": return $r("app.media.ic_sidebar_right");
    case "plus": return $r("app.media.ic_plus");
    case "message_plus": return $r("app.media.ic_message_plus");
    case "refresh": return $r("app.media.ic_refresh");
    case "dots": return $r("app.media.ic_dots");
    case "cloud": return $r("app.media.ic_cloud");
    case "search": return $r("app.media.ic_search");
    case "folder": return $r("app.media.ic_folder");
    case "x": return $r("app.media.ic_x");
    case "chevron_down": return $r("app.media.ic_chevron_down");
    case "chevron_right": return $r("app.media.ic_chevron_right");
    case "chevron_up": return $r("app.media.ic_chevron_up");
    case "check": return $r("app.media.ic_check");
    case "circle_check": return $r("app.media.ic_circle_check");
    case "circle_dashed": return $r("app.media.ic_circle_dashed");
    case "alert_circle": return $r("app.media.ic_alert_circle");
    case "shield_question": return $r("app.media.ic_shield_question");
    case "message_question": return $r("app.media.ic_message_question");
    case "mic": return $r("app.media.ic_mic");
    case "stop_filled": return $r("app.media.ic_stop_filled");
    case "copy": return $r("app.media.ic_copy");
    case "edit": return $r("app.media.ic_edit");
    case "pin": return $r("app.media.ic_pin");
    case "pin_off": return $r("app.media.ic_pin_off");
    case "archive": return $r("app.media.ic_archive");
    case "trash": return $r("app.media.ic_trash");
    case "paperclip": return $r("app.media.ic_paperclip");
    case "photo": return $r("app.media.ic_photo");
    case "brain": return $r("app.media.ic_brain");
    case "terminal": return $r("app.media.ic_terminal");
    case "eye": return $r("app.media.ic_eye");
    case "world": return $r("app.media.ic_world");
    case "robot": return $r("app.media.ic_robot");
    case "tool": return $r("app.media.ic_tool");
    case "git_branch": return $r("app.media.ic_git_branch");
    case "git_diff": return $r("app.media.ic_git_diff");
    case "file_text": return $r("app.media.ic_file_text");
    case "bolt": return $r("app.media.ic_bolt");
    case "clock": return $r("app.media.ic_clock");
    case "star": return $r("app.media.ic_star");
    case "star_filled": return $r("app.media.ic_star_filled");
    case "eye_off": return $r("app.media.ic_eye_off");
    case "circle": return $r("app.media.ic_circle");
  }
}

function parseColor(raw: string): common2D.Color {
  const trimmed = raw.trim();
  if (trimmed.startsWith("#")) {
    const hex = trimmed.slice(1);
    if (hex.length === 3) {
      const r = parseInt(hex[0] + hex[0], 16);
      const g = parseInt(hex[1] + hex[1], 16);
      const b = parseInt(hex[2] + hex[2], 16);
      return { alpha: 255, red: isNaN(r) ? 128 : r, green: isNaN(g) ? 128 : g, blue: isNaN(b) ? 128 : b };
    }
    if (hex.length === 6) {
      const r = parseInt(hex.slice(0, 2), 16);
      const g = parseInt(hex.slice(2, 4), 16);
      const b = parseInt(hex.slice(4, 6), 16);
      return { alpha: 255, red: isNaN(r) ? 128 : r, green: isNaN(g) ? 128 : g, blue: isNaN(b) ? 128 : b };
    }
    if (hex.length === 8) {
      // ArkUI uses #AARRGGBB for 8-digit hex strings
      const a = parseInt(hex.slice(0, 2), 16);
      const r = parseInt(hex.slice(2, 4), 16);
      const g = parseInt(hex.slice(4, 6), 16);
      const b = parseInt(hex.slice(6, 8), 16);
      return {
        alpha: isNaN(a) ? 255 : a,
        red: isNaN(r) ? 128 : r,
        green: isNaN(g) ? 128 : g,
        blue: isNaN(b) ? 128 : b,
      };
    }
  }
  return { alpha: 255, red: 128, green: 128, blue: 128 };
}

const filterCache: Map<string, drawing.ColorFilter> = new Map<string, drawing.ColorFilter>();

function getStrokeColorFilter(colorHex: string): drawing.ColorFilter {
  const cached = filterCache.get(colorHex);
  if (cached !== undefined) {
    return cached;
  }
  const color = parseColor(colorHex);
  const filter = drawing.ColorFilter.createBlendModeColorFilter(color, drawing.BlendMode.SRC_IN);
  if (filterCache.size > 128) {
    const oldest = filterCache.keys().next().value as string | undefined;
    if (oldest !== undefined) {
      filterCache.delete(oldest);
    }
  }
  filterCache.set(colorHex, filter);
  return filter;
}

@ComponentV2
export struct T3Icon {
  @Param name: T3IconName = "circle";
  @Param iconSize: number = 18;
  @Param color: string = "#888888";

  build() {
    if (FILLED_ICONS.has(this.name)) {
      Image(iconResource(this.name))
        .width(this.iconSize)
        .height(this.iconSize)
        .objectFit(ImageFit.Contain)
        .fillColor(this.color)
        .draggable(false)
    } else {
      Image(iconResource(this.name))
        .width(this.iconSize)
        .height(this.iconSize)
        .objectFit(ImageFit.Contain)
        .colorFilter(getStrokeColorFilter(this.color))
        .draggable(false)
    }
  }
}
