/**
 * Usage dashboard: renders per-provider quota buckets with linear progress bars.
 */

import { preferencesStore, themeStore } from "t3runtime";
import type { UsageBucket, UsageSummary } from "./ForgeModels.ets";

@ComponentV2
export struct UsageDashboard {
  @Param usage: UsageSummary | null = null;
  @Param usageList: UsageSummary[] = [];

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
    if (preferencesStore.usageLimitsShowUsed) {
      return `${bucket.used}/${bucket.limit} ${bucket.unit} used`;
    }
    const remaining = Math.max(0, bucket.limit - bucket.used);
    return `${remaining}/${bucket.limit} ${bucket.unit} left`;
  }

  build() {
    Column({ space: 14 }) {
      if (this.summaries().length > 0) {
        List({ space: 12 }) {
          ForEach(this.summaries(), (summary: UsageSummary) => {
            ListItem() {
              Column({ space: 10 }) {
                Text(summary.model.length > 0 ? `${summary.provider} · ${summary.model}` : summary.provider)
                  .fontSize(15)
                  .fontWeight(FontWeight.Medium)
                  .fontColor(themeStore.text)
                  .width("100%")

                ForEach(summary.buckets, (bucket: UsageBucket) => {
                  Column({ space: 4 }) {
                    Row() {
                      Text(bucket.label)
                        .fontSize(13)
                        .fontColor(themeStore.text)
                        .layoutWeight(1)
                      Text(this.displayLabel(bucket))
                        .fontSize(12)
                        .fontColor(themeStore.textMuted)
                    }
                    .width("100%")
                    Progress({ value: this.displayValue(bucket), total: bucket.limit, type: ProgressType.Linear })
                      .width("100%")
                      .color(
                        bucket.limit > 0 && bucket.used / bucket.limit > 0.9 ? themeStore.error : themeStore.accent,
                      )
                  }
                  .width("100%")
                }, (bucket: UsageBucket) => `${bucket.label}-${preferencesStore.usageLimitsShowUsed ? 1 : 0}`)
              }
              .width("100%")
              .padding(12)
              .backgroundColor(themeStore.surface)
              .borderRadius(8)
            }
          }, (summary: UsageSummary) => `${summary.provider}-${summary.model}`)
        }
        .width("100%")
        .layoutWeight(1)
      } else {
        Text("No provider usage quotas reported yet")
          .fontSize(14)
          .fontColor(themeStore.textMuted)
          .margin({ top: 20 })
      }
    }
    .width("100%")
    .height("100%")
    .padding(12)
  }
}
