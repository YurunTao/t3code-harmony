/**
 * Native HarmonyOS tactile feedback manager (`@kit.SensorServiceKit` vibrator).
 *
 * Uses preset haptic waveforms (`haptic.effect.soft` / `hard` / `sharp` / `haptic.clock.timer` /
 * `haptic.notice.*`) with automatic capability probing (`isSupportEffect`) and short duration
 * fallback for devices or emulators without preset effect support.
 *
 * Streaming haptics mirror the official `apps/mobile-nitro` 320ms throttle (`shouldTickStreamHaptic`).
 */

import { vibrator } from "@kit.SensorServiceKit";
import { AppStateManager } from "./AppStateManager.ets";

const STREAM_HAPTIC_THROTTLE_MS: number = 320;

export class HapticsManager {
  private effectSupportCache: Map<string, boolean> = new Map<string, boolean>();
  private lastStreamTickAt: number = 0;

  private canVibrate(): boolean {
    try {
      return AppStateManager.current() !== "background";
    } catch {
      return true;
    }
  }

  private playDuration(durationMs: number, usage: vibrator.Usage): void {
    try {
      const effect: vibrator.VibrateTime = {
        type: "time",
        duration: durationMs,
      };
      const attr: vibrator.VibrateAttribute = {
        id: 0,
        usage,
      };
      vibrator.startVibration(effect, attr).catch(() => undefined);
    } catch {
      // Device lacks vibrator or permission unavailable
    }
  }

  private playPreset(
    effectId: string,
    fallbackMs: number,
    usage: vibrator.Usage,
    intensity: number = 100,
  ): void {
    if (!this.canVibrate()) {
      return;
    }
    const cached = this.effectSupportCache.get(effectId);
    if (cached === true) {
      this.startPresetEffect(effectId, fallbackMs, usage, intensity);
      return;
    }
    if (cached === false) {
      this.playDuration(fallbackMs, usage);
      return;
    }
    try {
      vibrator
        .isSupportEffect(effectId)
        .then((supported: boolean) => {
          this.effectSupportCache.set(effectId, supported);
          if (supported) {
            this.startPresetEffect(effectId, fallbackMs, usage, intensity);
          } else {
            this.playDuration(fallbackMs, usage);
          }
        })
        .catch(() => {
          this.effectSupportCache.set(effectId, false);
          this.playDuration(fallbackMs, usage);
        });
    } catch {
      this.effectSupportCache.set(effectId, false);
      this.playDuration(fallbackMs, usage);
    }
  }

  private startPresetEffect(
    effectId: string,
    fallbackMs: number,
    usage: vibrator.Usage,
    intensity: number,
  ): void {
    try {
      const effect: vibrator.VibratePreset = {
        type: "preset",
        effectId,
        count: 1,
        intensity,
      };
      const attr: vibrator.VibrateAttribute = {
        id: 0,
        usage,
      };
      vibrator.startVibration(effect, attr).catch(() => {
        this.playDuration(fallbackMs, usage);
      });
    } catch {
      this.playDuration(fallbackMs, usage);
    }
  }

  /** Very light tap (expand/collapse, jump-to-bottom, menu open, copy). */
  tap(): void {
    this.playPreset("haptic.effect.soft", 10, "touch", 70);
  }

  /** Crisp selection tick (tabs, filter pills, checkboxes, switches, model chips). */
  selection(): void {
    this.playPreset("haptic.clock.timer", 8, "touch", 75);
  }

  /** Medium tactile impact (send message, stop, approve plan, submit answer). */
  impact(): void {
    this.playPreset("haptic.effect.hard", 16, "touch", 85);
  }

  /** Subtle throttled tick while assistant replies stream in (matches official 320ms window). */
  streamTick(): void {
    const now = Date.now();
    if (now - this.lastStreamTickAt < STREAM_HAPTIC_THROTTLE_MS) {
      return;
    }
    this.lastStreamTickAt = now;
    this.playPreset("haptic.effect.soft", 8, "touch", 55);
  }

  /** Confirmation / completion feedback (copied, paired, approved). */
  success(): void {
    this.playPreset("haptic.notice.success", 18, "notification", 90);
  }

  /** Warning feedback (destructive confirm prompt, dismiss, decline). */
  warning(): void {
    this.playPreset("haptic.notice.warning", 24, "notification", 90);
  }

  /** Error feedback. */
  error(): void {
    this.playPreset("haptic.notice.fail", 28, "notification", 95);
  }
}

export const hapticsManager: HapticsManager = new HapticsManager();
