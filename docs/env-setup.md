# 环境配置说明

> 最后更新 2026-12-23

Stellar One 没有 `.env` 文件：App 只含可公开的值（写在代码里），所有密钥放在 Supabase 或 GitHub 的 Secrets 中。仓库根目录的 `.env.example` 列出全部变量名，和下表一致。

## 变量一览

| 名称 | 用途 | 示例值 | 是否密钥 | 放在哪里 | 从哪里获取 |
|---|---|---|---|---|---|
| `SUPABASE_URL` | App 和函数访问 Supabase | `https://<project>.supabase.co` | 否 | iOS `Core/AppConfig.swift`；Android `app/build.gradle.kts`；函数由平台自动注入 | Supabase › Project Settings › API |
| `SUPABASE_ANON_KEY` | App 的公开访问密钥（权限受 RLS 限制） | `eyJ…`（anon JWT） | 否（可公开） | 同上 | 同上 |
| `SUPABASE_SERVICE_ROLE_KEY` | 函数以服务端身份读写数据库 | — | **是** | 由平台自动注入函数，不需手动设置 | 平台自动提供 |
| `STRIPE_SECRET_KEY` | 创建 PaymentIntent、读取手续费 | `sk_test_…` / `sk_live_…` | **是** | Supabase › Edge Functions › Secrets | Stripe Dashboard › Developers › API keys |
| `STRIPE_PUBLISHABLE_KEY` | 返回给 App 打开 PaymentSheet | `pk_test_…` / `pk_live_…` | 否（可公开） | Supabase › Edge Functions › Secrets | 同上 |
| `STRIPE_WEBHOOK_SECRET` | 验证 Stripe 回调签名 | `whsec_…` | **是** | Supabase › Edge Functions › Secrets | Stripe Dashboard › Webhooks › 对应 endpoint |
| `ASC_KEY_ID` | 上传 TestFlight | `ABC123DEFG` | 否 | GitHub › Settings › Secrets › Actions | App Store Connect › 用户和访问 › 集成 › API 密钥 |
| `ASC_ISSUER_ID` | 上传 TestFlight | UUID | 否 | 同上 | 同上 |
| `ASC_KEY_P8` | 上传 TestFlight 的私钥 | `-----BEGIN PRIVATE KEY-----…` | **是** | 同上 | 同上（只能下载一次） |

## 规则
- **可公开**：`SUPABASE_URL`、`SUPABASE_ANON_KEY`、`STRIPE_PUBLISHABLE_KEY` 可以出现在 App 里。
- **密钥**：`SUPABASE_SERVICE_ROLE_KEY`、`STRIPE_SECRET_KEY`、`STRIPE_WEBHOOK_SECRET`、`ASC_KEY_P8` 绝不能进入 App 或代码仓库，只放在上表指定的 Secrets 中，由老板在控制台设置。
- 测试环境用 Stripe `sk_test_` / `pk_test_`；正式上线前换成 `sk_live_` / `pk_live_`，并为正式模式重新建 webhook，更新 `STRIPE_WEBHOOK_SECRET`。
