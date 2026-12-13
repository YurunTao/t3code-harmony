/**
 * Phase 0 debug page — the smallest surface that exercises the whole runtime:
 * pair with a `t3` server from a pairing URL, then list the registered environments. It proves the
 * native host, the bundled connection graph, secure-storage persistence, and the ArkUI layer all wire
 * together on device. Later phases replace this with the full session list / chat timeline.
 */

import { T3RuntimeClient } from "t3runtime";
import type { EnvironmentSummary } from "t3runtime";

function errorMessage(error: Object): string {
  return error instanceof Error ? error.message : String(error);
}

@Entry
@Component
struct Index {
  @State pairingUrl: string = "";
  @State statusMessage: string = "Idle";
  @State environments: EnvironmentSummary[] = [];
  @State isBusy: boolean = false;

  aboutToAppear(): void {
    this.refresh();
  }

  async refresh(): Promise<void> {
    try {
      const result = await T3RuntimeClient.shared().listEnvironments();
      this.environments = result.slice();
      this.statusMessage = `Loaded ${this.environments.length} environment(s)`;
    } catch (error) {
      this.statusMessage = `Error: ${errorMessage(error as Object)}`;
    }
  }

  async pair(): Promise<void> {
    const url = this.pairingUrl.trim();
    if (url.length === 0) {
      this.statusMessage = "Enter a pairing URL first";
      return;
    }
    this.isBusy = true;
    try {
      const environmentId = await T3RuntimeClient.shared().registerPairing({ pairingUrl: url });
      this.statusMessage = `Paired environment: ${environmentId}`;
      this.pairingUrl = "";
      await this.refresh();
    } catch (error) {
      this.statusMessage = `Pairing failed: ${errorMessage(error as Object)}`;
    } finally {
      this.isBusy = false;
    }
  }

  build() {
    Column() {
      Text("T3 Code")
        .fontSize(28)
        .fontWeight(FontWeight.Bold)
        .margin({ top: 24, bottom: 8 })

      Text("Remote control for your t3 coding-agent server")
        .fontSize(13)
        .fontColor("#888888")
        .margin({ bottom: 20 })

      TextInput({ placeholder: "Pairing URL (from `t3 pair`)", text: this.pairingUrl })
        .height(44)
        .margin({ left: 16, right: 16 })
        .onChange((value: string) => {
          this.pairingUrl = value;
        })

      Row({ space: 12 }) {
        Button("Pair")
          .onClick(() => {
            this.pair();
          })
          .enabled(!this.isBusy)
        Button("Refresh")
          .onClick(() => {
            this.refresh();
          })
          .enabled(!this.isBusy)
          .backgroundColor("#555555")
      }
      .margin({ top: 12 })

      Text(this.statusMessage)
        .fontSize(13)
        .fontColor("#666666")
        .margin({ top: 16, left: 16, right: 16 })

      List({ space: 8 }) {
        ForEach(this.environments, (item: EnvironmentSummary) => {
          ListItem() {
            Column() {
              Text(item.label)
                .fontSize(16)
                .fontWeight(FontWeight.Medium)
              Text(item.environmentId)
                .fontSize(12)
                .fontColor("#999999")
            }
            .alignItems(HorizontalAlign.Start)
            .width("100%")
            .padding(12)
          }
        }, (item: EnvironmentSummary) => item.environmentId)
      }
      .width("100%")
      .layoutWeight(1)
      .margin({ top: 12 })
    }
    .width("100%")
    .height("100%")
  }
}
