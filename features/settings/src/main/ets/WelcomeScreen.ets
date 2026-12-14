/**
 * Official Welcome hero screen matching `apps/mobile-nitro/src/features/connection/WelcomeScreen.tsx`.
 * Pure black canvas, clean typographic mark, white rounded-18 primary CTA for T3 Connect, and subtle
 * underlined secondary action for direct LAN/Tailscale pairing.
 */

import { tr } from "t3runtime";
import { breakpointStore } from "uikit";

@ComponentV2
export struct WelcomeScreen {
  @Event onSignIn: () => void = (): void => {};
  @Event onPairLocally: () => void = (): void => {};

  build() {
    Column() {
      Column({ space: 0 }) {
        // Subtle glowing monogram emblem
        Column() {
          Text("T3")
            .fontSize(30)
            .fontWeight(FontWeight.Bold)
            .fontColor("#ffffff")
            .letterSpacing(-1)
        }
        .width(72)
        .height(72)
        .borderRadius(20)
        .backgroundColor("#141418")
        .border({ width: 1, color: "#2c2c34" })
        .justifyContent(FlexAlign.Center)
        .alignItems(HorizontalAlign.Center)
        .margin({ bottom: 28 })

        Text(tr("Welcome to T3 Code", "欢迎使用 T3 Code"))
          .fontSize(30)
          .lineHeight(37)
          .fontWeight(FontWeight.Bold)
          .fontColor("#ffffff")
          .textAlign(TextAlign.Center)

        Text(
          tr(
            "Sign in once to connect to all your computers.",
            "一次登录，随时连接你的所有开发主机。",
          ),
        )
          .fontSize(16)
          .lineHeight(23)
          .fontColor("#aaa9b2")
          .textAlign(TextAlign.Center)
          .maxLines(3)
          .constraintSize({ maxWidth: 264 })
          .margin({ top: 12 })

        Button() {
          Row({ space: 8 }) {
            Text(tr("Sign in to T3 Connect", "登录 T3 Connect"))
              .fontSize(16)
              .fontWeight(FontWeight.Bold)
              .fontColor("#000000")
            Text("→")
              .fontSize(17)
              .fontWeight(FontWeight.Bold)
              .fontColor("#000000")
          }
        }
        .width("100%")
        .height(54)
        .borderRadius(18)
        .backgroundColor("#ffffff")
        .margin({ top: 36 })
        .onClick(() => {
          this.onSignIn();
        })

        Column({ space: 2 }) {
          Text(tr("Connect locally instead", "改为局域网配对连接"))
            .fontSize(15)
            .fontColor("#aaa9b2")
          Divider()
            .color("#626168")
            .strokeWidth(1)
            .width(156)
        }
        .width("100%")
        .height(50)
        .justifyContent(FlexAlign.Center)
        .alignItems(HorizontalAlign.Center)
        .margin({ top: 8 })
        .onClick(() => {
          this.onPairLocally();
        })
      }
      .width("100%")
      .constraintSize({ maxWidth: 360 })
      .padding({ left: 24, right: 24 })
      .alignItems(HorizontalAlign.Center)
    }
    .width("100%")
    .height("100%")
    .backgroundColor("#000000")
    .padding({
      top: breakpointStore.topInsetVp,
      bottom: breakpointStore.bottomInsetVp,
      left: breakpointStore.leftInsetVp,
      right: breakpointStore.rightInsetVp,
    })
    .justifyContent(FlexAlign.Center)
    .alignItems(HorizontalAlign.Center)
  }
}
