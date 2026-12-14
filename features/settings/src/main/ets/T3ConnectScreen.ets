/**
 * T3 Connect account & cloud relay screen (port of `T3ConnectProfilePage` + `HybridT3Clerk` sign-in sheet).
 *
 * Supports:
 *  - Google OAuth & GitHub OAuth via HarmonyOS system browser + deep-link callback (plus manual callback paste fallback)
 *  - Native Email 6-digit verification code / password sign-in (works even without Google access)
 *  - Signed-in profile card, pending machine approval requests, and 1-tap Connect / Deregister for cloud servers
 */

import {
  CloudStore,
  localizeEnvPhase,
  localizeHostRequestStatus,
  themeStore,
  tr,
  type CloudEnvironmentView,
  type CloudHostRequestView,
  type EmailSignInChallengeView,
} from "t3runtime";

function availabilityColor(availability: string): string {
  if (availability === "online") {
    return themeStore.p.online;
  }
  if (availability === "checking") {
    return themeStore.p.working;
  }
  if (availability === "error") {
    return themeStore.p.danger;
  }
  return themeStore.p.tertiary;
}

@ComponentV2
export struct T3ConnectScreen {
  @Param cloudStore: CloudStore = new CloudStore();
  @Event onConnected: () => void = (): void => {};

  @Local email: string = "";
  @Local secret: string = "";
  @Local activeSignInId: string = "";
  @Local activeEmailStrategy: string = "";
  @Local manualCallbackUrl: string = "";
  @Local showManualCallback: boolean = false;

  private submitEmail(): void {
    if (this.activeSignInId.length === 0) {
      this.cloudStore.startEmailSignIn(this.email, (challenge: EmailSignInChallengeView) => {
        if (challenge.completed) {
          this.resetEmailForm();
        } else {
          this.activeSignInId = challenge.signInId;
          this.activeEmailStrategy = challenge.strategy;
          this.secret = "";
        }
      });
    } else {
      this.cloudStore.completeEmailSignIn(this.activeSignInId, this.activeEmailStrategy, this.secret, () => {
        this.resetEmailForm();
      });
    }
  }

  private resetEmailForm(): void {
    this.activeSignInId = "";
    this.activeEmailStrategy = "";
    this.secret = "";
  }

  build() {
    Column({ space: 14 }) {
      if (this.cloudStore.account === null) {
        // ---- Signed-out: Official Sign in to T3 Connect card ----
        Column({ space: 14 }) {
          Column({ space: 4 }) {
            Text("T3 Connect")
              .fontSize(12)
              .fontWeight(FontWeight.Bold)
              .fontColor(themeStore.p.primary)
            Text(tr("Sign in to T3 Connect", "登录 T3 Connect"))
              .fontSize(20)
              .fontWeight(FontWeight.Bold)
              .fontColor(themeStore.p.foreground)
            Text(
              tr(
                "Sign in with Google, GitHub, or your email to access all linked computers from anywhere.",
                "使用 Google、GitHub 或邮箱登录，随时随地连接所有已绑定的开发主机。",
              ),
            )
              .fontSize(13)
              .lineHeight(19)
              .fontColor(themeStore.p.muted)
          }
          .alignItems(HorizontalAlign.Start)
          .width("100%")

          // Google & GitHub OAuth buttons
          Row({ space: 10 }) {
            Button() {
              Row({ space: 6 }) {
                Text("G")
                  .fontSize(15)
                  .fontWeight(FontWeight.Bold)
                  .fontColor(themeStore.p.foreground)
                Text("Google")
                  .fontSize(14)
                  .fontWeight(FontWeight.Medium)
                  .fontColor(themeStore.p.foreground)
              }
            }
            .layoutWeight(1)
            .height(44)
            .borderRadius(14)
            .backgroundColor(themeStore.p.cardAlt)
            .border({ width: 1, color: themeStore.p.border })
            .enabled(!this.cloudStore.busy)
            .onClick(() => {
              this.cloudStore.startOAuth("oauth_google");
            })

            Button() {
              Row({ space: 6 }) {
                Text("GH")
                  .fontSize(13)
                  .fontWeight(FontWeight.Bold)
                  .fontColor(themeStore.p.foreground)
                Text("GitHub")
                  .fontSize(14)
                  .fontWeight(FontWeight.Medium)
                  .fontColor(themeStore.p.foreground)
              }
            }
            .layoutWeight(1)
            .height(44)
            .borderRadius(14)
            .backgroundColor(themeStore.p.cardAlt)
            .border({ width: 1, color: themeStore.p.border })
            .enabled(!this.cloudStore.busy)
            .onClick(() => {
              this.cloudStore.startOAuth("oauth_github");
            })
          }
          .width("100%")

          // OAuth pending helper + manual callback paste fallback
          if (this.cloudStore.pendingOAuth || this.showManualCallback) {
            Column({ space: 8 }) {
              Text(
                tr(
                  "Finish sign-in in the browser. You will return here automatically, or paste the callback URL below if the browser stayed open.",
                  "请在浏览器中完成登录。完成后会自动跳转回来；若未自动跳转，可将回调链接粘贴到下方。",
                ),
              )
                .fontSize(12)
                .lineHeight(17)
                .fontColor(themeStore.p.muted)
                .width("100%")
              Row({ space: 8 }) {
                TextInput({ placeholder: "com.t3tools.t3code://callback?...", text: this.manualCallbackUrl })
                  .layoutWeight(1)
                  .height(40)
                  .fontSize(13)
                  .borderRadius(12)
                  .backgroundColor(themeStore.p.inputBackground)
                  .fontColor(themeStore.p.foreground)
                  .placeholderColor(themeStore.p.placeholder)
                  .onChange((v: string) => {
                    this.manualCallbackUrl = v;
                  })
                Button(tr("Finish", "完成"))
                  .fontSize(13)
                  .height(40)
                  .borderRadius(12)
                  .backgroundColor(themeStore.p.primary)
                  .fontColor(themeStore.p.primaryForeground)
                  .enabled(!this.cloudStore.busy && this.manualCallbackUrl.trim().length > 0)
                  .onClick(() => {
                    this.cloudStore.completeOAuth(this.manualCallbackUrl);
                  })
              }
              .width("100%")
            }
            .width("100%")
            .padding(12)
            .borderRadius(14)
            .backgroundColor(themeStore.p.cardAlt)
          }

          Row({ space: 10 }) {
            Divider().layoutWeight(1).color(themeStore.p.borderSubtle)
            Text(tr("or with email", "或使用邮箱登录"))
              .fontSize(12)
              .fontColor(themeStore.p.tertiary)
            Divider().layoutWeight(1).color(themeStore.p.borderSubtle)
          }
          .width("100%")

          // Native Email OTP / Password flow
          TextInput({ placeholder: tr("Email address", "邮箱地址"), text: this.email })
            .width("100%")
            .height(44)
            .fontSize(14)
            .borderRadius(14)
            .backgroundColor(themeStore.p.inputBackground)
            .fontColor(themeStore.p.foreground)
            .placeholderColor(themeStore.p.placeholder)
            .onChange((v: string) => {
              this.email = v;
              if (this.activeSignInId.length > 0) {
                this.resetEmailForm();
              }
            })

          if (this.activeSignInId.length > 0) {
            TextInput({
              placeholder:
                this.activeEmailStrategy === "password"
                  ? tr("Password", "密码")
                  : tr("6-digit verification code", "6 位邮箱验证码"),
              text: this.secret,
            })
              .width("100%")
              .height(44)
              .fontSize(14)
              .borderRadius(14)
              .type(this.activeEmailStrategy === "password" ? InputType.Password : InputType.Normal)
              .backgroundColor(themeStore.p.inputBackground)
              .fontColor(themeStore.p.foreground)
              .placeholderColor(themeStore.p.placeholder)
              .onChange((v: string) => {
                this.secret = v;
              })
              .onSubmit(() => {
                this.submitEmail();
              })
          }

          Button(
            this.cloudStore.busy
              ? tr("Working…", "处理中…")
              : this.activeSignInId.length > 0
                ? tr("Verify & Sign in", "验证并登录")
                : tr("Continue with email", "使用邮箱继续"),
          )
            .width("100%")
            .height(46)
            .fontSize(15)
            .fontWeight(FontWeight.Medium)
            .borderRadius(14)
            .backgroundColor(themeStore.p.primary)
            .fontColor(themeStore.p.primaryForeground)
            .enabled(!this.cloudStore.busy && this.email.trim().length > 0)
            .onClick(() => {
              this.submitEmail();
            })

          if (!this.cloudStore.pendingOAuth && !this.showManualCallback) {
            Text(tr("Have an OAuth callback URL? Paste manually", "已有 OAuth 回调链接？点此手动粘贴"))
              .fontSize(12)
              .fontColor(themeStore.p.tertiary)
              .onClick(() => {
                this.showManualCallback = true;
              })
          }
        }
        .width("100%")
        .padding(16)
        .borderRadius(20)
        .backgroundColor(themeStore.p.groupedCard)
        .border({ width: 1, color: themeStore.p.borderSubtle })
      } else {
        // ---- Signed-in: Account card + Pending requests + Registered servers ----
        Row({ space: 12 }) {
          Column() {
            Text(
              (this.cloudStore.account.name.length > 0
                ? this.cloudStore.account.name[0]
                : this.cloudStore.account.email.length > 0
                  ? this.cloudStore.account.email[0]
                  : "T"
              ).toUpperCase(),
            )
              .fontSize(18)
              .fontWeight(FontWeight.Bold)
              .fontColor(themeStore.p.primaryForeground)
          }
          .width(42)
          .height(42)
          .borderRadius(21)
          .backgroundColor(themeStore.p.primary)
          .justifyContent(FlexAlign.Center)
          .alignItems(HorizontalAlign.Center)

          Column({ space: 2 }) {
            Text(
              this.cloudStore.account.name.length > 0 ? this.cloudStore.account.name : tr("T3 Account", "T3 账号"),
            )
              .fontSize(16)
              .fontWeight(FontWeight.Bold)
              .fontColor(themeStore.p.foreground)
              .maxLines(1)
              .textOverflow({ overflow: TextOverflow.Ellipsis })
            Text(
              this.cloudStore.account.email.length > 0
                ? this.cloudStore.account.email
                : this.cloudStore.account.userId,
            )
              .fontSize(13)
              .fontColor(themeStore.p.muted)
              .maxLines(1)
              .textOverflow({ overflow: TextOverflow.Ellipsis })
          }
          .alignItems(HorizontalAlign.Start)
          .layoutWeight(1)

          Button(tr("Sign out", "退出登录"))
            .fontSize(12)
            .height(32)
            .borderRadius(10)
            .backgroundColor(themeStore.p.dangerBackground)
            .fontColor(themeStore.p.danger)
            .enabled(!this.cloudStore.busy)
            .onClick(() => {
              this.cloudStore.signOut();
            })
        }
        .width("100%")
        .padding(14)
        .borderRadius(20)
        .backgroundColor(themeStore.p.groupedCard)
        .border({ width: 1, color: themeStore.p.borderSubtle })

        // Pending host link requests
        if (this.cloudStore.hostRequests.length > 0) {
          Column({ space: 8 }) {
            Text(tr("MACHINE APPROVAL REQUESTS", "主机接入审批请求"))
              .fontSize(11)
              .fontWeight(FontWeight.Bold)
              .fontColor(themeStore.p.muted)
              .width("100%")
              .padding({ left: 4 })

            ForEach(this.cloudStore.hostRequests, (req: CloudHostRequestView) => {
              Column({ space: 8 }) {
                Row({ space: 8 }) {
                  Text(req.label)
                    .fontSize(15)
                    .fontWeight(FontWeight.Medium)
                    .fontColor(themeStore.p.foreground)
                    .layoutWeight(1)
                  Text(localizeHostRequestStatus(req.status))
                    .fontSize(11)
                    .fontColor(themeStore.p.working)
                }
                .width("100%")

                if (req.status === "pending") {
                  Row({ space: 8 }) {
                    Button(tr("Approve", "批准"))
                      .fontSize(13)
                      .height(34)
                      .layoutWeight(1)
                      .borderRadius(10)
                      .backgroundColor(themeStore.p.primary)
                      .fontColor(themeStore.p.primaryForeground)
                      .onClick(() => {
                        this.cloudStore.decideHostRequest(req.requestId, true, req.hostKeyThumbprint);
                      })
                    Button(tr("Reject", "拒绝"))
                      .fontSize(13)
                      .height(34)
                      .layoutWeight(1)
                      .borderRadius(10)
                      .backgroundColor(themeStore.p.dangerBackground)
                      .fontColor(themeStore.p.danger)
                      .onClick(() => {
                        this.cloudStore.decideHostRequest(req.requestId, false, req.hostKeyThumbprint);
                      })
                  }
                  .width("100%")
                }
              }
              .width("100%")
              .padding(14)
              .borderRadius(16)
              .backgroundColor(themeStore.p.groupedCard)
              .border({ width: 1, color: themeStore.p.borderSubtle })
            }, (req: CloudHostRequestView) => `${req.requestId}-${req.status}`)
          }
          .width("100%")
        }

        // Cloud Environments discovery card
        Column({ space: 10 }) {
          Row({ space: 8 }) {
            Text(
              tr(
                `T3 CONNECT SERVERS (${this.cloudStore.cloudEnvironments.length})`,
                `T3 CONNECT 云端主机 (${this.cloudStore.cloudEnvironments.length})`,
              ),
            )
              .fontSize(11)
              .fontWeight(FontWeight.Bold)
              .fontColor(themeStore.p.muted)
              .layoutWeight(1)
            Button(this.cloudStore.busy ? "…" : tr("Refresh", "刷新"))
              .fontSize(12)
              .height(28)
              .borderRadius(10)
              .backgroundColor(themeStore.p.secondaryFill)
              .fontColor(themeStore.p.secondaryFillForeground)
              .enabled(!this.cloudStore.busy)
              .onClick(() => {
                this.cloudStore.refreshCloud();
              })
          }
          .width("100%")

          if (this.cloudStore.cloudEnvironments.length === 0) {
            Text(
              this.cloudStore.busy
                ? tr("Loading linked cloud environments…", "正在加载已绑定的云端主机…")
                : tr(
                    "No computers linked to this T3 Connect account yet. Enable T3 Connect on your desktop or run `t3 connect`.",
                    "该 T3 Connect 账号暂未绑定主机。请在电脑端开启 T3 Connect 或运行 `t3 connect`。",
                  ),
            )
              .fontSize(13)
              .lineHeight(19)
              .fontColor(themeStore.p.muted)
              .width("100%")
              .padding({ top: 4, bottom: 4 })
          } else {
            ForEach(this.cloudStore.cloudEnvironments, (env: CloudEnvironmentView) => {
              Row({ space: 10 }) {
                Column()
                  .width(9)
                  .height(9)
                  .borderRadius(5)
                  .backgroundColor(availabilityColor(env.availability))

                Column({ space: 2 }) {
                  Text(env.label.length > 0 ? env.label : env.environmentId)
                    .fontSize(15)
                    .fontWeight(FontWeight.Medium)
                    .fontColor(themeStore.p.foreground)
                    .maxLines(1)
                    .textOverflow({ overflow: TextOverflow.Ellipsis })
                  Text(
                    `${localizeEnvPhase(env.availability)} · ${
                      env.providerKind === "cloudflare_tunnel"
                        ? tr("Managed tunnel", "托管隧道")
                        : tr("Relay", "云端中继")
                    }`,
                  )
                    .fontSize(12)
                    .fontColor(themeStore.p.muted)
                  if (env.error.length > 0) {
                    Text(env.error)
                      .fontSize(11)
                      .fontColor(themeStore.p.danger)
                      .maxLines(2)
                  }
                }
                .alignItems(HorizontalAlign.Start)
                .layoutWeight(1)

                if (env.connected) {
                  Button(tr("Open", "已添加"))
                    .fontSize(12)
                    .fontWeight(FontWeight.Medium)
                    .height(30)
                    .fontColor(themeStore.p.online)
                    .padding({ left: 10, right: 10, top: 0, bottom: 0 })
                    .borderRadius(8)
                    .backgroundColor(`${themeStore.p.online}20`)
                    .onClick(() => {
                      this.onConnected();
                    })
                } else {
                  Button(tr("Connect", "连接"))
                    .fontSize(12)
                    .height(30)
                    .borderRadius(10)
                    .backgroundColor(themeStore.p.primary)
                    .fontColor(themeStore.p.primaryForeground)
                    .onClick(() => {
                      this.cloudStore.connectCloudEnvironment(env.environmentId, env.label);
                      this.onConnected();
                    })
                }
              }
              .width("100%")
              .padding({ top: 8, bottom: 8 })
            }, (env: CloudEnvironmentView) => `${env.environmentId}-${env.availability}-${env.connected ? 1 : 0}`)
          }
        }
        .width("100%")
        .padding(14)
        .borderRadius(20)
        .backgroundColor(themeStore.p.groupedCard)
        .border({ width: 1, color: themeStore.p.borderSubtle })
      }

      if (this.cloudStore.errorMessage.length > 0) {
        Text(this.cloudStore.errorMessage)
          .fontSize(13)
          .lineHeight(18)
          .fontColor(themeStore.p.danger)
          .width("100%")
          .padding(12)
          .borderRadius(14)
          .backgroundColor(themeStore.p.dangerBackground)
      } else if (this.cloudStore.statusMessage.length > 0) {
        Text(this.cloudStore.statusMessage)
          .fontSize(12)
          .fontColor(themeStore.p.muted)
          .width("100%")
          .padding({ left: 4, right: 4 })
      }
    }
    .width("100%")
    .padding({ left: 16, right: 16, top: 8, bottom: 8 })
  }
}
