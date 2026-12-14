/**
 * Pairing screen: paste a `t3 pair` URL, or scan its QR code. Presentational — the entry wires
 * `onPair` to the runtime's `registerPairing`. The QR scanner needs `@kit.ScanKit` (a device permission
 * flow); it is stubbed here and is a Gate 0 / Phase 1 wiring item.
 */

import { themeStore } from "t3runtime";

@ComponentV2
export struct PairingScreen {
  @Param onPair: (url: string) => void = (): void => {};
  @Local url: string = "";
  @Local status: string = "";

  private submit(): void {
    const trimmed = this.url.trim();
    if (trimmed.length === 0) {
      this.status = "Enter a pairing URL";
      return;
    }
    this.status = "Pairing…";
    this.onPair(trimmed);
  }

  build() {
    Column({ space: 12 }) {
      Text("Pair a device")
        .fontSize(18)
        .fontWeight(FontWeight.Bold)
        .fontColor(themeStore.text)
        .width("100%")

      Text("Run `t3 pair` on your computer and paste the URL here, or scan its QR code.")
        .fontSize(13)
        .fontColor(themeStore.textMuted)
        .width("100%")

      TextInput({ placeholder: "Pairing URL", text: this.url })
        .fontSize(14)
        .width("100%")
        .onChange((value: string) => {
          this.url = value;
        })

      Row({ space: 12 }) {
        Button("Pair")
          .fontSize(14)
          .layoutWeight(1)
          .backgroundColor(themeStore.accent)
          .fontColor("#ffffff")
          .onClick(() => {
            this.submit();
          })
        Button("Scan QR")
          .fontSize(14)
          .layoutWeight(1)
          .backgroundColor(themeStore.colors.secondary ?? themeStore.surface)
          .fontColor(themeStore.text)
          .onClick(() => {
            // TODO(phase-1): launch @kit.ScanKit扫码 to read the pairing QR, then submit().
            this.status = "QR scanning needs ScanKit wiring (Gate 0)";
          })
      }
      .width("100%")

      if (this.status.length > 0) {
        Text(this.status)
          .fontSize(12)
          .fontColor(themeStore.textMuted)
          .width("100%")
      }
    }
    .width("100%")
    .padding(16)
  }
}
