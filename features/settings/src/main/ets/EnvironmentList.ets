/**
 * Environment management: list paired environments with live connection phase, error detail,
 * select / retry / remove actions.
 */

import { themeStore, type EnvironmentSummary } from "t3runtime";

function statusColor(phase: string): string {
  if (phase === "connected") {
    return "#22c55e";
  }
  if (phase === "connecting" || phase === "backoff") {
    return "#f59e0b";
  }
  if (phase === "blocked") {
    return "#ef4444";
  }
  return "#888888";
}

@ComponentV2
export struct EnvironmentList {
  @Param environments: EnvironmentSummary[] = [];
  @Param selectedId: string = "";
  @Event onSelect: (environmentId: string) => void = (): void => {};
  @Event onRemove: (environmentId: string) => void = (): void => {};
  @Event onRetry: (environmentId: string) => void = (): void => {};

  build() {
    Column({ space: 8 }) {
      Text(`Paired Environments (${this.environments.length})`)
        .fontSize(16)
        .fontWeight(FontWeight.Bold)
        .fontColor(themeStore.text)
        .width("100%")
        .padding({ left: 16, top: 8, bottom: 4 })

      if (this.environments.length === 0) {
        Text("No environments paired yet.")
          .fontSize(13)
          .fontColor(themeStore.textMuted)
          .padding({ left: 16, right: 16, bottom: 12 })
          .width("100%")
      } else {
        Column({ space: 8 }) {
          ForEach(this.environments, (env: EnvironmentSummary) => {
            Row({ space: 8 }) {
              Text("●")
                .fontSize(11)
                .fontColor(statusColor(env.phase))
              Column({ space: 2 }) {
                Text(env.label.length > 0 ? env.label : env.environmentId)
                  .fontSize(14)
                  .fontWeight(FontWeight.Medium)
                  .fontColor(env.environmentId === this.selectedId ? themeStore.accent : themeStore.text)
                Text(`${env.phase} · ${env.environmentId}`)
                  .fontSize(11)
                  .fontColor(themeStore.textMuted)
                  .maxLines(1)
                  .textOverflow({ overflow: TextOverflow.Ellipsis })
                if (env.errorDetail.length > 0) {
                  Text(env.errorDetail)
                    .fontSize(11)
                    .fontColor(themeStore.error)
                    .maxLines(2)
                    .textOverflow({ overflow: TextOverflow.Ellipsis })
                }
              }
              .alignItems(HorizontalAlign.Start)
              .layoutWeight(1)

              Button("Retry")
                .fontSize(12)
                .height(30)
                .backgroundColor(themeStore.colors.secondary ?? themeStore.surface)
                .fontColor(themeStore.text)
                .onClick(() => {
                  this.onRetry(env.environmentId);
                })
              Button("Remove")
                .fontSize(12)
                .height(30)
                .backgroundColor(themeStore.colors.errorSurface ?? themeStore.surface)
                .fontColor(themeStore.error)
                .onClick(() => {
                  this.onRemove(env.environmentId);
                })
            }
            .width("100%")
            .padding(12)
            .backgroundColor(themeStore.surface)
            .borderRadius(8)
            .onClick(() => {
              this.onSelect(env.environmentId);
            })
          }, (env: EnvironmentSummary) => `${env.environmentId}-${env.phase}-${env.errorDetail}`)
        }
        .width("100%")
        .padding({ left: 12, right: 12, bottom: 16 })
      }
    }
    .width("100%")
  }
}
