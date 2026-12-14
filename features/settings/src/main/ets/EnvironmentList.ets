/**
 * Environment management: list paired environments with select / retry / remove. Presentational; the
 * entry binds it to EnvironmentStore + the runtime (removeEnvironment / retryEnvironment).
 */

import { themeStore, type EnvironmentSummary } from "t3runtime";

@ComponentV2
export struct EnvironmentList {
  @Param environments: EnvironmentSummary[] = [];
  @Param selectedId: string = "";
  @Event onSelect: (environmentId: string) => void = (): void => {};
  @Event onRemove: (environmentId: string) => void = (): void => {};
  @Event onRetry: (environmentId: string) => void = (): void => {};

  build() {
    Column() {
      Text("Environments")
        .fontSize(16)
        .fontWeight(FontWeight.Bold)
        .fontColor(themeStore.text)
        .width("100%")
        .padding({ left: 16, top: 12, bottom: 8 })

      List({ space: 6 }) {
        ForEach(this.environments, (env: EnvironmentSummary) => {
          ListItem() {
            Row({ space: 8 }) {
              Column({ space: 2 }) {
                Text(env.label.length > 0 ? env.label : env.environmentId)
                  .fontSize(14)
                  .fontColor(env.environmentId === this.selectedId ? themeStore.accent : themeStore.text)
                Text(env.environmentId)
                  .fontSize(11)
                  .fontColor(themeStore.textMuted)
              }
              .alignItems(HorizontalAlign.Start)
              .layoutWeight(1)

              Button("Retry")
                .fontSize(12)
                .backgroundColor(themeStore.colors.secondary ?? themeStore.surface)
                .fontColor(themeStore.text)
                .onClick(() => {
                  this.onRetry(env.environmentId);
                })
              Button("Remove")
                .fontSize(12)
                .backgroundColor(themeStore.colors.errorSurface ?? themeStore.surface)
                .fontColor(themeStore.error)
                .onClick(() => {
                  this.onRemove(env.environmentId);
                })
            }
            .width("100%")
            .padding(10)
            .backgroundColor(themeStore.surface)
            .borderRadius(8)
            .onClick(() => {
              this.onSelect(env.environmentId);
            })
          }
        }, (env: EnvironmentSummary) => env.environmentId)
      }
      .layoutWeight(1)
      .padding({ left: 12, right: 12 })
    }
    .width("100%")
    .height("100%")
  }
}
