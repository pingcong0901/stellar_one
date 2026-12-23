# 部署说明

> 最后更新 2026-12-23

## 1. 前置条件

| 项目 | 版本 / 说明 |
|---|---|
| iOS 构建 | macOS + Xcode 26（CI 使用 GitHub `macos` runner）；最低支持 iOS 17 |
| Android 构建 | JDK 17、Android SDK 35；Gradle Wrapper 自带（`android/gradlew`） |
| 文案生成 | Python 3（`scripts/gen_i18n.py`） |
| 数据库本地测试 | PostgreSQL 16（`scripts/test_supabase_local.sh`） |
| 账号 | Supabase 项目、Stripe 账号、Apple Developer（App Store Connect）、Google Play Console、GitHub 仓库 |

所有变量和密钥见 [`env-setup.md`](env-setup.md)。

## 2. 后端（Supabase）

按顺序执行，任何一步失败就停下：

1. **数据库迁移**：按文件名顺序执行 `supabase/migrations/` 中尚未执行的迁移（Supabase CLI `supabase db push`，或控制台 SQL 编辑器）。先用 `list_migrations` 或控制台对比线上已执行的迁移。
2. **演示数据**：`supabase/seed/seed.sql` 只用于本地或测试项目，**不要**在正式项目执行。
3. **Edge Functions**：部署 `supabase/functions/` 下的 `stripe-payment-sheet`、`stripe-webhook`、`delete-account`（`supabase functions deploy <name>`）。JWT 校验设置以 `supabase/config.toml` 为准：`stripe-webhook` 关闭，其余开启。
4. **Secrets**：在 Supabase › Edge Functions › Secrets 设置 `STRIPE_SECRET_KEY`、`STRIPE_PUBLISHABLE_KEY`、`STRIPE_WEBHOOK_SECRET`。
5. **Stripe webhook**：在 Stripe Dashboard 新建 endpoint `https://<project>.supabase.co/functions/v1/stripe-webhook`，订阅 `payment_intent.succeeded`、`payment_intent.payment_failed`、`charge.refunded`。
6. **Auth 设置**：Supabase › Authentication 中开启邮箱登录，按需开启邮箱验证，设置邮件模板和跳转地址。
7. **安全检查**：控制台 Advisors › Security，确认没有新增问题。

> 本项目的线上发布须按 CLAUDE.md 第 4 节「待上线」流程，由老板批准；删除类迁移需要老板书面批准。

## 3. iOS（TestFlight）

- 推送 `ios/**` 或 `shared/i18n/**` 到默认分支 `main` 时，GitHub Actions `ios-testflight.yml` 自动编译并上传 TestFlight（build 号自动递增）。**合并 PR 到 `main` 就等于发版。**
- 需要的 GitHub Secrets：`ASC_KEY_ID`、`ASC_ISSUER_ID`、`ASC_KEY_P8`。
- 其他 `claude/**` 分支推送 iOS 改动时，`ios-build.yml` 只做无签名编译检查，不上传。
- 手动构建：打开 `ios/StellarOne.xcodeproj`，选择 Team，Product › Archive。

## 4. Android

```bash
cd android && ./gradlew assembleRelease
```

上架 Google Play 需要配置签名（Play App Signing 或本地 keystore，keystore 和密码不得提交到仓库），然后用 `bundleRelease` 生成 AAB 上传 Play Console。目前仓库未配置自动发布。

## 5. 发布前检查

```bash
scripts/test_supabase_local.sh                                  # 数据库迁移 + RLS 测试
cd android && ./gradlew testDebugUnitTest verifyPaparazziDebug  # Android 单元与截图测试
```

## 6. 验证部署
1. 在 TestFlight 安装新版，注册一个测试账号，确认能登录、看到商品和定制价目。
2. 用 Stripe 测试卡 `4242 4242 4242 4242` 下单，确认订单变为「已付款」并生成发票。
3. 在 Stripe Dashboard › Webhooks 查看事件投递均为 2xx。
4. 用测试账号执行「删除账号」，确认可以删除并退出登录。

## 7. 回滚
- **App**：在 App Store Connect / Play Console 停止分发有问题的版本，让测试员回到上一版本；或回退代码后重新合并到 `main` 发出新 build。
- **Edge Function**：用上一版本的代码重新部署同名函数。
- **数据库**：迁移不自动回滚。需要撤销时写一个新的反向迁移，按「待上线」流程执行；涉及删除的需老板批准。不要直接手工改线上数据。
