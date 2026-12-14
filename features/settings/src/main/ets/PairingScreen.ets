/**
 * Pairing screen: supports pasting a `t3 pair` URL, entering a host + pairing code directly,
 * or scanning a pairing QR code via `@kit.ScanKit` (zero camera permission prompt).
 */

import { scanBarcode, scanCore } from "@kit.ScanKit";
import { BusinessError } from "@kit.BasicServicesKit";
import { themeStore, type PairingInput } from "t3runtime";

@ComponentV2
export struct PairingScreen {
  @Param busy: boolean = false;
  @Param externalStatus: string = "";
  @Event onPair: (input: PairingInput) => void = (): void => {};

  @Local mode: "url" | "manual" = "url";
  @Local url: string = "";
  @Local host: string = "";
  @Local pairingCode: string = "";
  @Local localStatus: string = "";

  private submit(): void {
    if (this.mode === "url") {
      const trimmed = this.url.trim();
      if (trimmed.length === 0) {
        this.localStatus = "Enter a pairing URL (from `t3 pair`)";
        return;
      }
      this.localStatus = "";
      this.onPair({ pairingUrl: trimmed });
      return;
    }
    const cleanHost = this.host.trim();
    const cleanCode = this.pairingCode.trim();
    if (cleanHost.length === 0 || cleanCode.length === 0) {
      this.localStatus = "Enter both server address and pairing code";
      return;
    }
    this.localStatus = "";
    this.onPair({ host: cleanHost, pairingCode: cleanCode });
  }

  private launchQrScan(): void {
    if (!canIUse("SystemCapability.Multimedia.Scan.ScanBarcode")) {
      this.localStatus = "QR scanning is not supported on this device. Paste the pairing URL instead.";
      return;
    }
    const context = this.getUIContext().getHostContext();
    if (context === undefined) {
      this.localStatus = "Host context unavailable";
      return;
    }
    const options: scanBarcode.ScanOptions = {
      scanTypes: [scanCore.ScanType.QR_CODE],
      enableMultiMode: false,
      enableAlbum: true,
    };
    scanBarcode
      .startScanForResult(context, options)
      .then((result: scanBarcode.ScanResult) => {
        const scanned = result.originalValue?.trim() ?? "";
        if (scanned.length === 0) {
          this.localStatus = "No QR code detected";
          return;
        }
        this.mode = "url";
        this.url = scanned;
        this.localStatus = "";
        this.onPair({ pairingUrl: scanned });
      })
      .catch((error: BusinessError) => {
        this.localStatus = `QR scan unavailable (${error?.message ?? String(error)}). Paste the pairing URL instead.`;
      });
  }

  private displayStatus(): string {
    if (this.localStatus.length > 0) {
      return this.localStatus;
    }
    return this.externalStatus;
  }

  build() {
    Column({ space: 12 }) {
      Text("Pair with T3 Code Server")
        .fontSize(20)
        .fontWeight(FontWeight.Bold)
        .fontColor(themeStore.text)
        .width("100%")

      Text("Run `t3 pair` on your computer (or LAN / Tailscale host), then paste the URL, enter host + code, or scan its QR code.")
        .fontSize(13)
        .fontColor(themeStore.textMuted)
        .width("100%")

      Row({ space: 8 }) {
        Button("Pairing URL")
          .fontSize(12)
          .height(30)
          .backgroundColor(this.mode === "url" ? themeStore.accent : (themeStore.colors.secondary ?? themeStore.surface))
          .fontColor(this.mode === "url" ? "#ffffff" : themeStore.text)
          .onClick(() => {
            this.mode = "url";
          })
        Button("Host + Code")
          .fontSize(12)
          .height(30)
          .backgroundColor(this.mode === "manual" ? themeStore.accent : (themeStore.colors.secondary ?? themeStore.surface))
          .fontColor(this.mode === "manual" ? "#ffffff" : themeStore.text)
          .onClick(() => {
            this.mode = "manual";
          })
      }
      .width("100%")

      if (this.mode === "url") {
        TextInput({ placeholder: "https://app.t3.codes/pair?host=...#token=...", text: this.url })
          .fontSize(14)
          .width("100%")
          .backgroundColor(themeStore.colors.input ?? themeStore.surface)
          .fontColor(themeStore.text)
          .placeholderColor(themeStore.textMuted)
          .onChange((value: string) => {
            this.url = value;
          })
          .onSubmit(() => {
            this.submit();
          })
      } else {
        TextInput({ placeholder: "http://10.0.2.2:3773 or http://192.168.x.x:3773", text: this.host })
          .fontSize(14)
          .width("100%")
          .backgroundColor(themeStore.colors.input ?? themeStore.surface)
          .fontColor(themeStore.text)
          .placeholderColor(themeStore.textMuted)
          .onChange((value: string) => {
            this.host = value;
          })
        TextInput({ placeholder: "Pairing code / token", text: this.pairingCode })
          .fontSize(14)
          .width("100%")
          .backgroundColor(themeStore.colors.input ?? themeStore.surface)
          .fontColor(themeStore.text)
          .placeholderColor(themeStore.textMuted)
          .onChange((value: string) => {
            this.pairingCode = value;
          })
          .onSubmit(() => {
            this.submit();
          })
      }

      Row({ space: 12 }) {
        Button(this.busy ? "Pairing…" : "Connect")
          .fontSize(14)
          .layoutWeight(1)
          .enabled(!this.busy)
          .backgroundColor(themeStore.accent)
          .fontColor("#ffffff")
          .onClick(() => {
            this.submit();
          })
        Button("Scan QR")
          .fontSize(14)
          .layoutWeight(1)
          .enabled(!this.busy)
          .backgroundColor(themeStore.colors.secondary ?? themeStore.surface)
          .fontColor(themeStore.text)
          .onClick(() => {
            this.launchQrScan();
          })
      }
      .width("100%")

      if (this.displayStatus().length > 0) {
        Text(this.displayStatus())
          .fontSize(12)
          .fontColor(themeStore.textMuted)
          .width("100%")
      }
    }
    .width("100%")
    .padding(16)
  }
}
