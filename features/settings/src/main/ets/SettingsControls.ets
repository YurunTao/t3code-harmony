/**
 * Shared ArkUI V2 grouped controls matching `apps/mobile-nitro/src/features/settings/controls.tsx`.
 * Every control reads `themeStore.p` reactively so Light/Dark & all 6 OKLCH themes update instantly.
 */

import { themeStore } from "t3runtime";

@ComponentV2
export struct SettingsSection {
  @Param title: string = "";
  @Param footer: string = "";
  @BuilderParam content: () => void;

  build() {
    Column({ space: 6 }) {
      if (this.title.length > 0) {
        Text(this.title.toUpperCase())
          .fontSize(11)
          .fontWeight(FontWeight.Bold)
          .letterSpacing(0.6)
          .fontColor(themeStore.p.muted)
          .padding({ left: 10, right: 10 })
          .width("100%")
      }

      Column({ space: 0 }) {
        this.content();
      }
      .width("100%")
      .borderRadius(16)
      .backgroundColor(themeStore.p.groupedCard)
      .border({ width: 1, color: themeStore.p.borderSubtle })
      .clip(true)

      if (this.footer.length > 0) {
        Text(this.footer)
          .fontSize(12)
          .lineHeight(17)
          .fontColor(themeStore.p.muted)
          .padding({ left: 10, right: 10, top: 2 })
          .width("100%")
      }
    }
    .width("100%")
  }
}

@ComponentV2
export struct SettingsNavRow {
  @Param icon: string = "•";
  @Param title: string = "";
  @Param subtitle: string = "";
  @Param detail: string = "";
  @Param selected: boolean = false;
  @Param disabled: boolean = false;
  @Param showChevron: boolean = true;
  @Param showDivider: boolean = true;
  @Event onTap: () => void = (): void => {};

  build() {
    Column({ space: 0 }) {
      Row({ space: 12 }) {
        Column() {
          Text(this.icon)
            .fontSize(14)
            .fontColor(
              this.selected
                ? themeStore.p.primaryForeground
                : this.disabled
                  ? themeStore.p.muted
                  : themeStore.p.foreground,
            )
        }
        .width(28)
        .height(28)
        .borderRadius(8)
        .backgroundColor(this.selected ? themeStore.p.primary : themeStore.p.cardAlt)
        .justifyContent(FlexAlign.Center)
        .alignItems(HorizontalAlign.Center)

        Column({ space: 2 }) {
          Text(this.title)
            .fontSize(15)
            .fontWeight(this.selected ? FontWeight.Bold : FontWeight.Medium)
            .fontColor(
              this.disabled
                ? themeStore.p.muted
                : this.selected
                  ? themeStore.p.primary
                  : themeStore.p.foreground,
            )
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
          if (this.subtitle.length > 0) {
            Text(this.subtitle)
              .fontSize(12)
              .fontColor(themeStore.p.muted)
              .maxLines(1)
              .textOverflow({ overflow: TextOverflow.Ellipsis })
          }
        }
        .alignItems(HorizontalAlign.Start)
        .layoutWeight(1)

        if (this.detail.length > 0) {
          Text(this.detail)
            .fontSize(13)
            .fontColor(themeStore.p.muted)
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
            .constraintSize({ maxWidth: 130 })
        }

        if (this.showChevron) {
          Text("›")
            .fontSize(18)
            .fontColor(themeStore.p.muted)
        }
      }
      .width("100%")
      .padding({ left: 14, right: 14, top: 11, bottom: 11 })
      .backgroundColor(this.selected ? themeStore.p.threadSelected : "transparent")
      .opacity(this.disabled ? 0.52 : 1)
      .onClick(() => {
        if (!this.disabled) {
          this.onTap();
        }
      })

      if (this.showDivider) {
        Divider()
          .color(themeStore.p.borderSubtle)
          .margin({ left: 54 })
      }
    }
    .width("100%")
  }
}

@ComponentV2
export struct SettingsChoiceRow {
  @Param title: string = "";
  @Param description: string = "";
  @Param selected: boolean = false;
  @Param disabled: boolean = false;
  @Param showDivider: boolean = true;
  @Event onSelect: () => void = (): void => {};

  build() {
    Column({ space: 0 }) {
      Row({ space: 12 }) {
        Column({ space: 3 }) {
          Text(this.title)
            .fontSize(15)
            .fontWeight(this.selected ? FontWeight.Bold : FontWeight.Medium)
            .fontColor(this.disabled ? themeStore.p.muted : themeStore.p.foreground)
          if (this.description.length > 0) {
            Text(this.description)
              .fontSize(12)
              .lineHeight(17)
              .fontColor(themeStore.p.muted)
          }
        }
        .alignItems(HorizontalAlign.Start)
        .layoutWeight(1)

        Column() {
          if (this.selected) {
            Text("✓")
              .fontSize(13)
              .fontWeight(FontWeight.Bold)
              .fontColor(themeStore.p.primaryForeground)
          }
        }
        .width(22)
        .height(22)
        .borderRadius(11)
        .backgroundColor(this.selected ? themeStore.p.primary : "transparent")
        .border({
          width: this.selected ? 0 : 1.5,
          color: themeStore.p.border,
        })
        .justifyContent(FlexAlign.Center)
        .alignItems(HorizontalAlign.Center)
      }
      .width("100%")
      .padding({ left: 14, right: 14, top: 12, bottom: 12 })
      .opacity(this.disabled ? 0.55 : 1)
      .onClick(() => {
        if (!this.disabled) {
          this.onSelect();
        }
      })

      if (this.showDivider) {
        Divider()
          .color(themeStore.p.borderSubtle)
          .margin({ left: 14 })
      }
    }
    .width("100%")
  }
}

@ComponentV2
export struct SettingsToggleRow {
  @Param title: string = "";
  @Param description: string = "";
  @Param value: boolean = false;
  @Param disabled: boolean = false;
  @Param showDivider: boolean = true;
  @Event onChange: (next: boolean) => void = (): void => {};

  build() {
    Column({ space: 0 }) {
      Row({ space: 12 }) {
        Column({ space: 3 }) {
          Text(this.title)
            .fontSize(15)
            .fontWeight(FontWeight.Medium)
            .fontColor(this.disabled ? themeStore.p.muted : themeStore.p.foreground)
          if (this.description.length > 0) {
            Text(this.description)
              .fontSize(12)
              .lineHeight(17)
              .fontColor(themeStore.p.muted)
          }
        }
        .alignItems(HorizontalAlign.Start)
        .layoutWeight(1)

        Toggle({ type: ToggleType.Switch, isOn: this.value })
          .selectedColor(themeStore.p.primary)
          .enabled(!this.disabled)
          .onChange((isOn: boolean) => {
            if (!this.disabled && isOn !== this.value) {
              this.onChange(isOn);
            }
          })
      }
      .width("100%")
      .padding({ left: 14, right: 14, top: 11, bottom: 11 })
      .opacity(this.disabled ? 0.55 : 1)

      if (this.showDivider) {
        Divider()
          .color(themeStore.p.borderSubtle)
          .margin({ left: 14 })
      }
    }
    .width("100%")
  }
}

@ComponentV2
export struct SettingsStepperRow {
  @Param title: string = "";
  @Param description: string = "";
  @Param valueLabel: string = "";
  @Param canDecrease: boolean = true;
  @Param canIncrease: boolean = true;
  @Param disabled: boolean = false;
  @Param showDivider: boolean = true;
  @Event onDecrease: () => void = (): void => {};
  @Event onIncrease: () => void = (): void => {};

  build() {
    Column({ space: 0 }) {
      Row({ space: 10 }) {
        Column({ space: 2 }) {
          Text(this.title)
            .fontSize(15)
            .fontWeight(FontWeight.Medium)
            .fontColor(this.disabled ? themeStore.p.muted : themeStore.p.foreground)
          if (this.description.length > 0) {
            Text(this.description)
              .fontSize(12)
              .fontColor(themeStore.p.muted)
          }
        }
        .alignItems(HorizontalAlign.Start)
        .layoutWeight(1)

        Row({ space: 8 }) {
          Button("−")
            .fontSize(16)
            .fontWeight(FontWeight.Bold)
            .width(32)
            .height(32)
            .padding(0)
            .borderRadius(16)
            .backgroundColor(themeStore.p.cardAlt)
            .fontColor(themeStore.p.foreground)
            .enabled(!this.disabled && this.canDecrease)
            .opacity(!this.disabled && this.canDecrease ? 1 : 0.4)
            .onClick(() => {
              this.onDecrease();
            })

          Text(this.valueLabel)
            .fontSize(14)
            .fontWeight(FontWeight.Medium)
            .fontColor(themeStore.p.foreground)
            .textAlign(TextAlign.Center)
            .constraintSize({ minWidth: 56 })

          Button("+")
            .fontSize(16)
            .fontWeight(FontWeight.Bold)
            .width(32)
            .height(32)
            .padding(0)
            .borderRadius(16)
            .backgroundColor(themeStore.p.cardAlt)
            .fontColor(themeStore.p.foreground)
            .enabled(!this.disabled && this.canIncrease)
            .opacity(!this.disabled && this.canIncrease ? 1 : 0.4)
            .onClick(() => {
              this.onIncrease();
            })
        }
      }
      .width("100%")
      .padding({ left: 14, right: 14, top: 11, bottom: 11 })

      if (this.showDivider) {
        Divider()
          .color(themeStore.p.borderSubtle)
          .margin({ left: 14 })
      }
    }
    .width("100%")
  }
}

@ComponentV2
export struct SettingsNote {
  @Param text: string = "";
  @Param tone: "muted" | "danger" | "success" = "muted";

  build() {
    Row() {
      Text(this.text)
        .fontSize(13)
        .lineHeight(18)
        .fontColor(
          this.tone === "danger"
            ? themeStore.p.danger
            : this.tone === "success"
              ? themeStore.p.online
              : themeStore.p.muted,
        )
        .width("100%")
    }
    .width("100%")
    .padding(12)
    .borderRadius(14)
    .backgroundColor(
      this.tone === "danger"
        ? themeStore.p.dangerBackground
        : this.tone === "success"
          ? `${themeStore.p.online}1A`
          : themeStore.p.cardAlt,
    )
    .border({
      width: 1,
      color: this.tone === "danger" ? `${themeStore.p.danger}44` : themeStore.p.borderSubtle,
    })
  }
}
