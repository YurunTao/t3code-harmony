/**
 * Environment management: list paired & T3 Connect environments in official grouped cards with
 * Cloud/Local badges, live status dots, and select / retry / remove actions.
 */

import { localizeEnvPhase, themeStore, tr, type EnvironmentSummary } from "t3runtime";

function statusColor(phase: string): string {
  if (phase === "connected") {
    return themeStore.p.online;
  }
  if (phase === "connecting" || phase === "backoff") {
    return themeStore.p.working;
  }
  if (phase === "blocked") {
    return themeStore.p.danger;
  }
  return themeStore.p.tertiary;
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
      Text(
        tr(
          `CONNECTED ENVIRONMENTS (${this.environments.length})`,
          `已连接环境 (${this.environments.length})`,
        ),
      )
        .fontSize(11)
        .fontWeight(FontWeight.Bold)
        .fontColor(themeStore.p.muted)
        .width("100%")
        .padding({ left: 20, top: 4 })

      if (this.environments.length === 0) {
        Column() {
          Text(
            tr(
              "No environments connected yet. Sign in to T3 Connect above or pair locally.",
              "暂未连接任何环境。请在上方登录 T3 Connect，或在下方进行局域网配对。",
            ),
          )
            .fontSize(13)
            .lineHeight(19)
            .fontColor(themeStore.p.muted)
            .width("100%")
        }
        .width("100%")
        .padding(16)
        .margin({ left: 16, right: 16 })
        .borderRadius(20)
        .backgroundColor(themeStore.p.groupedCard)
      } else {
        Column({ space: 8 }) {
          ForEach(this.environments, (env: EnvironmentSummary) => {
            Row({ space: 10 }) {
              Column()
                .width(9)
                .height(9)
                .borderRadius(5)
                .backgroundColor(statusColor(env.phase))

              Column({ space: 3 }) {
                Row({ space: 6 }) {
                  Text(env.label.length > 0 ? env.label : env.environmentId)
                    .fontSize(15)
                    .fontWeight(FontWeight.Medium)
                    .fontColor(
                      env.environmentId === this.selectedId ? themeStore.p.primary : themeStore.p.foreground,
                    )
                    .maxLines(1)
                    .textOverflow({ overflow: TextOverflow.Ellipsis })
                    .layoutWeight(1)

                  Text(env.isCloud ? tr("Cloud", "云端") : tr("Local", "局域网"))
                    .fontSize(10)
                    .fontWeight(FontWeight.Medium)
                    .fontColor(env.isCloud ? themeStore.p.working : themeStore.p.muted)
                    .padding({ left: 6, right: 6, top: 2, bottom: 2 })
                    .borderRadius(6)
                    .backgroundColor(themeStore.p.cardAlt)
                }
                .width("100%")

                Text(`${localizeEnvPhase(env.phase)} · ${env.environmentId.slice(0, 14)}…`)
                  .fontSize(11)
                  .fontColor(themeStore.p.muted)
                  .maxLines(1)

                if (env.errorDetail.length > 0) {
                  Text(env.errorDetail)
                    .fontSize(11)
                    .fontColor(themeStore.p.danger)
                    .maxLines(2)
                    .textOverflow({ overflow: TextOverflow.Ellipsis })
                }
              }
              .alignItems(HorizontalAlign.Start)
              .layoutWeight(1)

              Button("↻")
                .fontSize(14)
                .width(32)
                .height(32)
                .padding(0)
                .borderRadius(10)
                .backgroundColor(themeStore.p.cardAlt)
                .fontColor(themeStore.p.foreground)
                .onClick(() => {
                  this.onRetry(env.environmentId);
                })
              Button("✕")
                .fontSize(12)
                .width(32)
                .height(32)
                .padding(0)
                .borderRadius(10)
                .backgroundColor(themeStore.p.dangerBackground)
                .fontColor(themeStore.p.danger)
                .onClick(() => {
                  this.onRemove(env.environmentId);
                })
            }
            .width("100%")
            .padding(14)
            .backgroundColor(themeStore.p.groupedCard)
            .borderRadius(18)
            .border({
              width: 1,
              color: env.environmentId === this.selectedId ? themeStore.p.primary : themeStore.p.borderSubtle,
            })
            .onClick(() => {
              this.onSelect(env.environmentId);
            })
          }, (env: EnvironmentSummary) => `${env.environmentId}-${env.phase}-${env.errorDetail}-${env.isCloud ? 1 : 0}`)
        }
        .width("100%")
        .padding({ left: 16, right: 16, bottom: 8 })
      }
    }
    .width("100%")
  }
}
