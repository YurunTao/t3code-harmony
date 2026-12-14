/**
 * HarmonyOS NEXT native voice dictation service backed by `@kit.CoreSpeechKit` (`speechRecognizer`)
 * in built-in microphone streaming mode (`recognitionMode: 0`) + `@kit.AbilityKit` runtime
 * microphone permission (`ohos.permission.MICROPHONE`).
 *
 * Honors `preferencesStore.speechCustomWords`, `preferencesStore.speechStreaming`,
 * `preferencesStore.speechSilenceFiltering`, and `preferencesStore.speechRemoveFillerWords`.
 */

import { abilityAccessCtrl, common, type Permissions } from "@kit.AbilityKit";
import { speechRecognizer } from "@kit.CoreSpeechKit";
import { BusinessError } from "@kit.BasicServicesKit";
import { preferencesStore } from "./store/Preferences.ets";
import { tr } from "./store/I18n.ets";

function cleanFillerWords(text: string): string {
  if (!preferencesStore.speechRemoveFillerWords) {
    return text;
  }
  return text
    .replace(/^(?:嗯+|呃+|啊+|那个)[，,、\s]*/g, "")
    .replace(/[，,]\s*(?:嗯+|呃+|那个)(?=[，,。！？\s]|$)/g, "")
    .trim();
}

function parseHotwords(raw: string): string[] {
  const out: string[] = [];
  if (raw.trim().length === 0) {
    return out;
  }
  const parts = raw.split(/[,，\n;；]+/);
  for (let i = 0; i < parts.length; i++) {
    const w = parts[i].trim();
    if (w.length >= 2 && w.length <= 20 && out.length < 200) {
      out.push(w);
    }
  }
  return out;
}

export class VoiceInputManager {
  private abilityContext: common.UIAbilityContext | undefined = undefined;
  private engine: speechRecognizer.SpeechRecognitionEngine | undefined = undefined;
  private activeSessionId: string = "";
  private active: boolean = false;
  private starting: boolean = false;
  private committedClauses: string = "";
  private lastFinalClause: string = "";
  private onPartialCb: ((text: string, isFinal: boolean) => void) | null = null;
  private onStateCb: ((listening: boolean, error: string) => void) | null = null;
  private sessionSeq: number = 0;

  setContext(context?: common.UIAbilityContext): void {
    if (context !== undefined) {
      this.abilityContext = context;
    }
  }

  isListening(): boolean {
    return this.active;
  }

  private async ensureMicPermission(): Promise<boolean> {
    if (this.abilityContext === undefined) {
      return false;
    }
    try {
      const atManager = abilityAccessCtrl.createAtManager();
      const permissions: Array<Permissions> = ["ohos.permission.MICROPHONE"];
      const res = await atManager.requestPermissionsFromUser(this.abilityContext, permissions);
      if (res.authResults.length > 0 && res.authResults[0] === 0) {
        return true;
      }
      return false;
    } catch {
      return false;
    }
  }

  async start(
    onResult: (text: string, isFinal: boolean) => void,
    onStateChange: (listening: boolean, error: string) => void,
  ): Promise<void> {
    if (this.starting) {
      return;
    }
    if (this.active) {
      await this.stop();
      return;
    }
    this.starting = true;

    if (!canIUse("SystemCapability.AI.SpeechRecognizer")) {
      this.starting = false;
      onStateChange(
        false,
        tr("Native speech recognition is unavailable on this device.", "当前设备不支持原生语音识别能力。"),
      );
      return;
    }

    const granted = await this.ensureMicPermission();
    if (!granted) {
      this.starting = false;
      onStateChange(
        false,
        tr("Microphone permission denied. Please enable it in system Settings.", "未授予麦克风权限，请在系统设置中开启。"),
      );
      return;
    }

    this.onPartialCb = onResult;
    this.onStateCb = onStateChange;
    this.committedClauses = "";
    this.lastFinalClause = "";
    this.sessionSeq += 1;
    const sessionId = `t3voice_${Date.now()}_${this.sessionSeq}`;
    this.activeSessionId = sessionId;

    try {
      const extraCreate: Record<string, Object> = {};
      extraCreate["locate"] = "CN";
      extraCreate["recognizerMode"] = "long";
      const hotwords = parseHotwords(preferencesStore.speechCustomWords);
      if (hotwords.length > 0) {
        extraCreate["sysGeneralLexicon"] = hotwords;
      }
      const createParams: speechRecognizer.CreateEngineParams = {
        language: "zh-CN",
        online: 1,
        extraParams: extraCreate,
      };
      this.engine = await speechRecognizer.createEngine(createParams);

      const listener: speechRecognizer.RecognitionListener = {
        onStart: (_sid: string, _msg: string): void => {
          // Listening started
        },
        onEvent: (_sid: string, _code: number, _msg: string): void => {
          // VAD speech start/stop
        },
        onResult: (sid: string, result: speechRecognizer.SpeechRecognitionResult): void => {
          if (sid !== this.activeSessionId) {
            return;
          }
          const rawText = result.result ?? "";
          if (rawText.length === 0) {
            return;
          }
          const cleaned = cleanFillerWords(rawText);
          if (cleaned.length === 0) {
            return;
          }
          const clauseDone = result.isFinal === true;
          const allDone = result.isLast === true;
          if (!preferencesStore.speechStreaming && !clauseDone && !allDone) {
            return;
          }
          let fullText = "";
          if (clauseDone) {
            if (cleaned !== this.lastFinalClause) {
              this.committedClauses =
                this.committedClauses.length > 0 ? `${this.committedClauses}${cleaned}` : cleaned;
              this.lastFinalClause = cleaned;
            }
            fullText = this.committedClauses;
          } else {
            this.lastFinalClause = "";
            fullText = this.committedClauses.length > 0 ? `${this.committedClauses}${cleaned}` : cleaned;
          }
          if (fullText.length > 0 && this.onPartialCb !== null) {
            this.onPartialCb(fullText, allDone);
          }
        },
        onComplete: (sid: string, _msg: string): void => {
          if (sid === this.activeSessionId) {
            this.cleanupInternal("");
          }
        },
        onError: (sid: string, errorCode: number, errorMessage: string): void => {
          if (sid !== this.activeSessionId) {
            return;
          }
          const msg =
            errorMessage.length > 0
              ? `${errorMessage} (${errorCode})`
              : tr(`Speech recognition error (${errorCode})`, `语音识别异常 (${errorCode})`);
          this.cleanupInternal(msg);
        },
      };
      this.engine.setListener(listener);

      const extraStart: Record<string, Object> = {};
      extraStart["recognitionMode"] = 0; // 0 = built-in real-time microphone recording & streaming ASR
      extraStart["vadBegin"] = 5000;
      extraStart["vadEnd"] = preferencesStore.speechSilenceFiltering ? 2500 : 5000;
      extraStart["maxAudioDuration"] = 60000;
      const startParams: speechRecognizer.StartParams = {
        sessionId,
        audioInfo: {
          audioType: "pcm",
          sampleRate: 16000,
          soundChannel: 1,
          sampleBit: 16,
        },
        extraParams: extraStart,
      };
      this.engine.startListening(startParams);

      this.starting = false;
      this.active = true;
      onStateChange(true, "");
    } catch (error) {
      const biz = error as BusinessError;
      const detail = biz?.message ?? String(error);
      this.cleanupInternal(tr(`Voice input failed: ${detail}`, `启动语音输入失败：${detail}`));
    }
  }

  async stop(): Promise<void> {
    if (!this.active && this.engine === undefined) {
      return;
    }
    const sid = this.activeSessionId;
    this.active = false;
    if (this.engine !== undefined && sid.length > 0) {
      try {
        this.engine.finish(sid);
      } catch {
        // Ignore finish errors
      }
      // Give the engine a brief moment to emit final result before shutdown
      setTimeout(() => {
        if (!this.active && this.activeSessionId === sid) {
          this.cleanupInternal("");
        }
      }, 600);
    } else {
      this.cleanupInternal("");
    }
  }

  async cancel(): Promise<void> {
    const sid = this.activeSessionId;
    this.active = false;
    if (this.engine !== undefined && sid.length > 0) {
      try {
        this.engine.cancel(sid);
      } catch {
        // ignore
      }
    }
    this.cleanupInternal("");
  }

  private cleanupInternal(errorMessage: string): void {
    const cb = this.onStateCb;
    this.starting = false;
    this.active = false;
    this.activeSessionId = "";
    this.committedClauses = "";
    this.lastFinalClause = "";
    this.onPartialCb = null;
    this.onStateCb = null;
    const eng = this.engine;
    this.engine = undefined;
    if (eng !== undefined) {
      try {
        eng.shutdown();
      } catch {
        // ignore
      }
    }
    if (cb !== null) {
      cb(false, errorMessage);
    }
  }
}

export const voiceInputManager: VoiceInputManager = new VoiceInputManager();
