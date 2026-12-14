/**
 * Usage dashboard: per-provider/model quota buckets with progress bars. Presentational; bound to
 * ForgeStore.usage.
 */

import { themeStore } from "t3runtime";
import type { UsageBucket, UsageSummary } from "./ForgeModels.ets";

@ComponentV2
export struct UsageDashboard {
  @Param usage: UsageSummary | null = null;

  build() {
    Column({ space: 12 }) {
      if (this.usage !== null) {
        Text(`${this.usage.provider} · ${this.usage.model}`)
          .fontSize(15)
          .fontWeight(FontWeight.Medium)
          .fontColor(themeStore.text)
          .width("100%")

        ForEach(this.usage.buckets, (bucket: UsageBucket) => {
          Column({ space: 4 }) {
            Row() {
              Text(bucket.label)
                .fontSize(13)
                .fontColor(themeStore.text)
                .layoutWeight(1)
              Text(`${bucket.used}/${bucket.limit} ${bucket.unit}`)
                .fontSize(12)
                .fontColor(themeStore.textMuted)
            }
            .width("100%")
            Progress({ value: bucket.used, total: bucket.limit, type: ProgressType.Linear })
              .width("100%")
              .color(bucket.limit > 0 && bucket.used / bucket.limit > 0.9 ? themeStore.error : themeStore.accent)
          }
          .width("100%")
        }, (bucket: UsageBucket) => bucket.label)
      } else {
        Text("No usage data")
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
