/**
 * Local Pairing screen styled in the official grouped-card design: supports pasting a `t3 pair` URL,
 * entering host + pairing code, or scanning a QR code via `@kit.ScanKit`.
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
    Column({ space: 8 }) {
      Text("DIRECT LOCAL PAIRING")
        .fontSize(11)
        .fontWeight(FontWeight.Bold)
        .fontColor(themeStore.p.muted)
        .width("100%")
        .padding({ left: 4 })

      Column({ space: 12 }) {
        Text("Pair with a LAN or Tailscale computer")
          .fontSize(16)
          .fontWeight(FontWeight.Bold)
          .fontColor(themeStore.p.foreground)
          .width("100%")

        Text("Run `t3 pair` on your computer, then paste the URL, enter host + code, or scan its QR code.")
          .fontSize(13)
          .lineHeight(18)
          .fontColor(themeStore.p.muted)
          .width("100%")

        Row({ space: 8 }) {
          Button("Pairing URL")
            .fontSize(12)
            .height(32)
            .borderRadius(10)
            .layoutWeight(1)
            .backgroundColor(this.mode === "url" ? themeStore.p.primary : themeStore.p.cardAlt)
            .fontColor(this.mode === "url" ? themeStore.p.primaryForeground : themeStore.p.foreground)
            .onClick(() => {
              this.mode = "url";
            })
          Button("Host + Code")
            .fontSize(12)
            .height(32)
            .borderRadius(10)
            .layoutWeight(1)
            .backgroundColor(this.mode === "manual" ? themeStore.p.primary : themeStore.p.cardAlt)
            .fontColor(this.mode === "manual" ? themeStore.p.primaryForeground : themeStore.p.foreground)
            .onClick(() => {
              this.mode = "manual";
            })
        }
        .width("100%")

        if (this.mode === "url") {
          TextInput({ placeholder: "http://192.168.x.x:3773/pair#token=...", text: this.url })
            .fontSize(14)
            .height(44)
            .borderRadius(14)
            .width("100%")
            .backgroundColor(themeStore.p.inputBackground)
            .fontColor(themeStore.p.foreground)
            .placeholderColor(themeStore.p.placeholder)
            .onChange((value: string) => {
              this.url = value;
            })
            .onSubmit(() => {
              this.submit();
            })
        } else {
          TextInput({ placeholder: "http://192.168.x.x:3773", text: this.host })
            .fontSize(14)
            .height(44)
            .borderRadius(14)
            .width("100%")
            .backgroundColor(themeStore.p.inputBackground)
            .fontColor(themeStore.p.foreground)
            .placeholderColor(themeStore.p.placeholder)
            .onChange((value: string) => {
              this.host = value;
            })
          TextInput({ placeholder: "Pairing code / token", text: this.pairingCode })
            .fontSize(14)
            .height(44)
            .borderRadius(14)
            .width("100%")
            .backgroundColor(themeStore.p.inputBackground)
            .fontColor(themeStore.p.foreground)
            .placeholderColor(themeStore.p.placeholder)
            .onChange((value: string) => {
              this.pairingCode = value;
            })
            .onSubmit(() => {
              this.submit();
            })
        }

        Row({ space: 10 }) {
          Button(this.busy ? "Pairing…" : "Connect")
            .fontSize(14)
            .fontWeight(FontWeight.Medium)
            .height(44)
            .borderRadius(14)
            .layoutWeight(1)
            .enabled(!this.busy)
            .backgroundColor(themeStore.p.primary)
            .fontColor(themeStore.p.primaryForeground)
            .onClick(() => {
              this.submit();
            })
          Button("Scan QR")
            .fontSize(14)
            .height(44)
            .borderRadius(14)
            .layoutWeight(1)
            .enabled(!this.busy)
            .backgroundColor(themeStore.p.cardAlt)
            .fontColor(themeStore.p.foreground)
            .border({ width: 1, color: themeStore.p.border })
            .onClick(() => {
              this.launchQrScan();
            })
        }
        .width("100%")

        if (this.displayStatus().length > 0) {
          Text(this.displayStatus())
            .fontSize(12)
            .fontColor(themeStore.p.muted)
            .width("100%")
        }
      }
      .width("100%")
      .padding(16)
      .borderRadius(20)
      .backgroundColor(themeStore.p.groupedCard)
      .border({ width: 1, color: themeStore.p.borderSubtle })
    }
    .width("100%")
    .padding({ left: 16, right: 16, top: 4, bottom: 8 })
  }
}
