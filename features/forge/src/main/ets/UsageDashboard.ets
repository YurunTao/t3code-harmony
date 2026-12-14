/**
 * Usage dashboard: renders BOTH live subscription Quota Limits (Claude/Codex/Antigravity/Cursor
 * windows with remaining/used % & reset countdown) AND Cost & Token analytics (`24h / 7d / 30d / 90d`).
 */

import {
  localizeUsageBucketLabel,
  preferencesStore,
  themeStore,
  tr,
  type UsageAnalyticsView,
  type UsageModelBreakdownView,
  type UsageProviderBreakdownView,
} from "t3runtime";
import type { UsageBucket, UsageSummary } from "./ForgeModels.ets";

function formatResetsIn(iso: string): string {
  if (iso.length === 0) {
    return "";
  }
  const ms = Date.parse(iso);
  if (!Number.isFinite(ms)) {
    return "";
  }
  const diffMs = ms - Date.now();
  if (diffMs <= 0) {
    return tr("Resets soon", "即将重置");
  }
  const mins = Math.floor(diffMs / 60_000);
  if (mins < 60) {
    return tr(`Resets in ${mins}m`, `${mins} 分钟后重置`);
  }
  const hrs = Math.floor(mins / 60);
  const remMins = mins % 60;
  if (hrs < 24) {
    return tr(`Resets in ${hrs}h ${remMins}m`, `${hrs} 小时 ${remMins} 分后重置`);
  }
  const days = Math.floor(hrs / 24);
  const remHrs = hrs % 24;
  return tr(`Resets in ${days}d ${remHrs}h`, `${days} 天 ${remHrs} 小时后重置`);
}

function formatTokens(n: number): string {
  if (n >= 1_000_000_000) return `${(n / 1_000_000_000).toFixed(2)}B`;
  if (n >= 1_000_000) return `${(n / 1_000_000).toFixed(2)}M`;
  if (n >= 1_000) return `${(n / 1_000).toFixed(1)}K`;
  return `${Math.round(n)}`;
}

function formatUsd(n: number): string {
  if (n <= 0) return "$0.00";
  if (n < 0.01) return `$${n.toFixed(4)}`;
  return `$${n.toFixed(2)}`;
}

@ComponentV2
export struct UsageDashboard {
  @Param usage: UsageSummary | null = null;
  @Param usageList: UsageSummary[] = [];
  @Param analytics: UsageAnalyticsView | null = null;
  @Param mode: "limits" | "analytics" = "limits";
  @Param analyticsDays: number = 30;
  @Param loading: boolean = false;
  @Param errorMessage: string = "";
  @Event onRefresh: () => void = (): void => {};
  @Event onSelectDays: (days: number) => void = (): void => {};

  private summaries(): UsageSummary[] {
    if (this.usageList.length > 0) {
      return this.usageList;
    }
    return this.usage !== null ? [this.usage] : [];
  }

  private displayValue(bucket: UsageBucket): number {
    if (preferencesStore.usageLimitsShowUsed) {
      return bucket.used;
    }
    return Math.max(0, bucket.limit - bucket.used);
  }

  private displayLabel(bucket: UsageBucket): string {
    if (bucket.unit === "%") {
      if (preferencesStore.usageLimitsShowUsed) {
        return tr(`${bucket.used}% used`, `已用 ${bucket.used}%`);
      }
      const remaining = Math.max(0, 100 - bucket.used);
      return tr(`${remaining}% left`, `剩余 ${remaining}%`);
    }
    if (preferencesStore.usageLimitsShowUsed) {
      return `${bucket.used}/${bucket.limit} ${bucket.unit}`;
    }
    const remaining = Math.max(0, bucket.limit - bucket.used);
    return tr(`${remaining}/${bucket.limit} ${bucket.unit} left`, `剩余 ${remaining}/${bucket.limit} ${bucket.unit}`);
  }

  private barColor(bucket: UsageBucket): string {
    const usedRatio = bucket.limit > 0 ? bucket.used / bucket.limit : 0;
    if (usedRatio >= 0.9) return themeStore.p.danger;
    if (usedRatio >= 0.7) return themeStore.p.warningForeground;
    return themeStore.p.primary;
  }

  @Builder
  windowButton(days: number, label: string) {
    Button(label)
      .fontSize(12)
      .fontWeight(this.analyticsDays === days ? FontWeight.Bold : FontWeight.Normal)
      .height(30)
      .layoutWeight(1)
      .borderRadius(10)
      .backgroundColor(this.analyticsDays === days ? themeStore.p.primary : themeStore.p.cardAlt)
      .fontColor(this.analyticsDays === days ? themeStore.p.primaryForeground : themeStore.p.foreground)
      .onClick(() => {
        this.onSelectDays(days);
      })
  }

  build() {
    Column({ space: 12 }) {
      if (this.errorMessage.length > 0) {
        Text(this.errorMessage)
          .fontSize(12)
          .fontColor(themeStore.p.danger)
          .width("100%")
          .padding(10)
          .borderRadius(12)
          .backgroundColor(themeStore.p.dangerBackground)
      }

      if (this.mode === "limits") {
        if (this.loading && this.summaries().length === 0) {
          Column({ space: 10 }) {
            LoadingProgress().width(28).height(28).color(themeStore.p.primary)
            Text(tr("Checking provider quota limits…", "正在查询提供商额度…"))
              .fontSize(13)
              .fontColor(themeStore.p.muted)
          }
          .width("100%")
          .padding({ top: 48 })
          .alignItems(HorizontalAlign.Center)
        } else if (this.summaries().length > 0) {
          List({ space: 12 }) {
            ForEach(this.summaries(), (summary: UsageSummary) => {
              ListItem() {
                Column({ space: 12 }) {
                  Row({ space: 8 }) {
                    Text(summary.provider)
                      .fontSize(15)
                      .fontWeight(FontWeight.Bold)
                      .fontColor(themeStore.p.foreground)
                      .layoutWeight(1)
                    if (summary.model.length > 0) {
                      Text(summary.model)
                        .fontSize(11)
                        .fontColor(themeStore.p.muted)
                        .maxLines(1)
                        .textOverflow({ overflow: TextOverflow.Ellipsis })
                    }
                  }
                  .width("100%")

                  ForEach(summary.buckets, (bucket: UsageBucket) => {
                    Column({ space: 5 }) {
                      Row({ space: 8 }) {
                        Text(localizeUsageBucketLabel(bucket.label))
                          .fontSize(13)
                          .fontWeight(FontWeight.Medium)
                          .fontColor(themeStore.p.foreground)
                          .layoutWeight(1)
                        Text(this.displayLabel(bucket))
                          .fontSize(12)
                          .fontWeight(FontWeight.Medium)
                          .fontColor(themeStore.p.secondary)
                      }
                      .width("100%")

                      Progress({
                        value: this.displayValue(bucket),
                        total: Math.max(1, bucket.limit),
                        type: ProgressType.Linear,
                      })
                        .width("100%")
                        .height(8)
                        .color(this.barColor(bucket))
                        .backgroundColor(themeStore.p.cardAlt)

                      if (bucket.resetsAt.length > 0) {
                        Text(formatResetsIn(bucket.resetsAt))
                          .fontSize(11)
                          .fontColor(themeStore.p.tertiary)
                          .width("100%")
                      }
                    }
                    .width("100%")
                  }, (bucket: UsageBucket) => `${bucket.label}-${bucket.used}-${bucket.resetsAt}-${preferencesStore.usageLimitsShowUsed ? 1 : 0}`)
                }
                .width("100%")
                .padding(14)
                .backgroundColor(themeStore.p.groupedCard)
                .borderRadius(16)
                .border({ width: 1, color: themeStore.p.borderSubtle })
              }
            }, (summary: UsageSummary) => `${summary.provider}-${summary.model}-${summary.buckets.length}`)
          }
          .width("100%")
          .layoutWeight(1)
        } else {
          Column({ space: 12 }) {
            Text(tr("No provider quota limits reported yet", "暂未获取到提供商订阅额度"))
              .fontSize(15)
              .fontWeight(FontWeight.Medium)
              .fontColor(themeStore.p.muted)
            Text(
              tr(
                "Tap Refresh to probe connected providers (Claude, Codex, Antigravity, Cursor), or switch to Cost & Tokens for transcript usage.",
                "点击刷新探测已连接提供商的实时额度，或切换到“费用与 Token”查看历史用量统计。",
              ),
            )
              .fontSize(12)
              .fontColor(themeStore.p.tertiary)
              .textAlign(TextAlign.Center)
              .constraintSize({ maxWidth: 320 })
            Button(this.loading ? tr("Refreshing…", "刷新中…") : tr("Refresh Limits", "刷新额度"))
              .fontSize(13)
              .fontWeight(FontWeight.Medium)
              .height(36)
              .padding({ left: 16, right: 16, top: 0, bottom: 0 })
              .borderRadius(12)
              .backgroundColor(themeStore.p.primary)
              .fontColor(themeStore.p.primaryForeground)
              .enabled(!this.loading)
              .onClick(() => {
                this.onRefresh();
              })
          }
          .width("100%")
          .padding({ top: 44 })
          .alignItems(HorizontalAlign.Center)
        }
      } else {
        // ---- Cost & Tokens Analytics ----
        Row({ space: 6 }) {
          this.windowButton(1, tr("24h", "24小时"))
          this.windowButton(7, tr("7d", "7天"))
          this.windowButton(30, tr("30d", "30天"))
          this.windowButton(90, tr("90d", "90天"))
        }
        .width("100%")

        if (this.loading && this.analytics === null) {
          Column({ space: 10 }) {
            LoadingProgress().width(28).height(28).color(themeStore.p.primary)
            Text(tr("Scanning provider transcripts…", "正在统计历史对话用量…"))
              .fontSize(13)
              .fontColor(themeStore.p.muted)
          }
          .width("100%")
          .padding({ top: 40 })
          .alignItems(HorizontalAlign.Center)
        } else if (this.analytics !== null) {
          Scroll() {
            Column({ space: 12 }) {
              // Hero KPI row
              Row({ space: 10 }) {
                Column({ space: 4 }) {
                  Text(tr("Estimated Cost", "估算费用"))
                    .fontSize(11)
                    .fontColor(themeStore.p.muted)
                  Text(formatUsd(this.analytics.totalCostUsd))
                    .fontSize(22)
                    .fontWeight(FontWeight.Bold)
                    .fontColor(themeStore.p.foreground)
                }
                .alignItems(HorizontalAlign.Start)
                .layoutWeight(1)
                .padding(14)
                .borderRadius(14)
                .backgroundColor(themeStore.p.groupedCard)
                .border({ width: 1, color: themeStore.p.borderSubtle })

                Column({ space: 4 }) {
                  Text(tr("Total Tokens", "总 Token 数"))
                    .fontSize(11)
                    .fontColor(themeStore.p.muted)
                  Text(formatTokens(this.analytics.totalTokens))
                    .fontSize(22)
                    .fontWeight(FontWeight.Bold)
                    .fontColor(themeStore.p.foreground)
                }
                .alignItems(HorizontalAlign.Start)
                .layoutWeight(1)
                .padding(14)
                .borderRadius(14)
                .backgroundColor(themeStore.p.groupedCard)
                .border({ width: 1, color: themeStore.p.borderSubtle })
              }
              .width("100%")

              // Token breakdown strip
              Row({ space: 8 }) {
                Column({ space: 2 }) {
                  Text(tr("Input", "输入")).fontSize(11).fontColor(themeStore.p.muted)
                  Text(formatTokens(this.analytics.inputTokens)).fontSize(14).fontWeight(FontWeight.Medium).fontColor(themeStore.p.foreground)
                }
                .layoutWeight(1)
                .alignItems(HorizontalAlign.Center)

                Column({ space: 2 }) {
                  Text(tr("Output", "输出")).fontSize(11).fontColor(themeStore.p.muted)
                  Text(formatTokens(this.analytics.outputTokens)).fontSize(14).fontWeight(FontWeight.Medium).fontColor(themeStore.p.foreground)
                }
                .layoutWeight(1)
                .alignItems(HorizontalAlign.Center)

                Column({ space: 2 }) {
                  Text(tr("Cache Read", "缓存命中")).fontSize(11).fontColor(themeStore.p.muted)
                  Text(formatTokens(this.analytics.cacheReadTokens)).fontSize(14).fontWeight(FontWeight.Medium).fontColor(themeStore.p.done)
                }
                .layoutWeight(1)
                .alignItems(HorizontalAlign.Center)

                Column({ space: 2 }) {
                  Text(tr("Sessions", "会话数")).fontSize(11).fontColor(themeStore.p.muted)
                  Text(`${this.analytics.sessions}`).fontSize(14).fontWeight(FontWeight.Medium).fontColor(themeStore.p.foreground)
                }
                .layoutWeight(1)
                .alignItems(HorizontalAlign.Center)
              }
              .width("100%")
              .padding(12)
              .borderRadius(14)
              .backgroundColor(themeStore.p.groupedCard)
              .border({ width: 1, color: themeStore.p.borderSubtle })

              if (this.analytics.providers.length > 0) {
                Column({ space: 10 }) {
                  Text(tr("BY PROVIDER", "按提供商"))
                    .fontSize(11)
                    .fontWeight(FontWeight.Bold)
                    .fontColor(themeStore.p.muted)
                    .width("100%")

                  ForEach(this.analytics.providers, (prov: UsageProviderBreakdownView) => {
                    Row({ space: 8 }) {
                      Text(prov.provider)
                        .fontSize(14)
                        .fontWeight(FontWeight.Medium)
                        .fontColor(themeStore.p.foreground)
                        .layoutWeight(1)
                      Text(formatTokens(prov.totalTokens))
                        .fontSize(12)
                        .fontColor(themeStore.p.muted)
                      Text(formatUsd(prov.costUsd))
                        .fontSize(13)
                        .fontWeight(FontWeight.Bold)
                        .fontColor(themeStore.p.foreground)
                        .constraintSize({ minWidth: 56 })
                        .textAlign(TextAlign.End)
                    }
                    .width("100%")
                  }, (prov: UsageProviderBreakdownView) => `${prov.provider}-${prov.totalTokens}`)
                }
                .width("100%")
                .padding(14)
                .borderRadius(16)
                .backgroundColor(themeStore.p.groupedCard)
                .border({ width: 1, color: themeStore.p.borderSubtle })
              }

              if (this.analytics.models.length > 0) {
                Column({ space: 10 }) {
                  Text(tr("BY MODEL", "按模型"))
                    .fontSize(11)
                    .fontWeight(FontWeight.Bold)
                    .fontColor(themeStore.p.muted)
                    .width("100%")

                  ForEach(this.analytics.models, (m: UsageModelBreakdownView) => {
                    Column({ space: 3 }) {
                      Row({ space: 8 }) {
                        Text(m.model)
                          .fontSize(13)
                          .fontWeight(FontWeight.Medium)
                          .fontColor(themeStore.p.foreground)
                          .maxLines(1)
                          .textOverflow({ overflow: TextOverflow.Ellipsis })
                          .layoutWeight(1)
                        Text(formatUsd(m.costUsd))
                          .fontSize(13)
                          .fontWeight(FontWeight.Bold)
                          .fontColor(themeStore.p.foreground)
                      }
                      .width("100%")
                      Text(
                        `${m.provider} · ${formatTokens(m.totalTokens)} ${tr("tokens", "Token")} (${tr("in", "输入")} ${formatTokens(m.inputTokens)} / ${tr("out", "输出")} ${formatTokens(m.outputTokens)})`,
                      )
                        .fontSize(11)
                        .fontColor(themeStore.p.muted)
                        .width("100%")
                    }
                    .width("100%")
                  }, (m: UsageModelBreakdownView) => `${m.provider}-${m.model}-${m.totalTokens}`)
                }
                .width("100%")
                .padding(14)
                .borderRadius(16)
                .backgroundColor(themeStore.p.groupedCard)
                .border({ width: 1, color: themeStore.p.borderSubtle })
              }
            }
            .width("100%")
            .padding({ bottom: 24 })
          }
          .align(Alignment.Top)
          .layoutWeight(1)
          .width("100%")
        } else {
          Column({ space: 10 }) {
            Text(tr("No usage data in this window", "该时间范围内暂无用量记录"))
              .fontSize(14)
              .fontColor(themeStore.p.muted)
            Button(tr("Scan Usage", "刷新统计"))
              .fontSize(13)
              .height(34)
              .borderRadius(12)
              .backgroundColor(themeStore.p.primary)
              .fontColor(themeStore.p.primaryForeground)
              .onClick(() => {
                this.onRefresh();
              })
          }
          .width("100%")
          .padding({ top: 44 })
          .alignItems(HorizontalAlign.Center)
        }
      }
    }
    .width("100%")
    .height("100%")
    .padding(12)
  }
}
