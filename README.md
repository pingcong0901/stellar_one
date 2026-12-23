# Stellar One

Stellar Tech Studio 官方商业 App · iOS + Android 原生双端

| | iOS | Android |
|---|---|---|
| 技术栈 | SwiftUI · Observation · Swift Charts（iOS 17+） | Jetpack Compose · Material 3（Android 8.0+ / API 26） |
| 标题 | 所有页面标题居中、固定在最顶部，无副标题；所有筛选栏为原生分段控件（iOS `UISegmentedControl`，Android Material 3 分段按钮，胶囊合并式） | 同左 |
| 风格 | iOS 高级简约：白/黑单色、胶囊按钮、圆形图标按钮；iOS 26 起圆形按钮使用 Liquid Glass | 高级简约：同一套单色设计语言，胶囊按钮、圆形图标按钮、胶囊导航指示器 |
| 深浅色 | 默认跟随系统（浅色 = 纯白，深色 = 纯黑），可在「我 › 外观」改为浅色 / 深色 | 同左（原生 AppCompat 夜间模式） |
| 图标 / 启动页 | 原生 Launch Screen：白/黑底 + 居中图标 | 原生 SplashScreen API：白/黑底 + 居中图标 |
| 语言 | 中文 / English / Bahasa Melayu，使用系统原生「App 语言」（设置 › Stellar One › 语言） | 同三语，App 内切换，使用原生 per-app language（`AppCompatDelegate.setApplicationLocales`，Android 13+ 亦可在系统设置中切换） |

## 角色与页面

一个 App、三种角色、五大页面。用邮箱 + 密码登录 / 注册（Supabase Auth），角色由服务端 `so_profiles.role` 决定（新注册一律是客户，代理 / 管理员由管理员在后台设置），每个页面按角色显示不同内容：

| 页面 | 客户 Customer | 代理 Agent | 管理员 Admin |
|---|---|---|---|
| 首页 | 广告位（自动轮播）、当前项目、精选推荐 | 广告位、本月佣金/客户/线索/转化率、分享目录、最新线索 | 广告位、营收/订单/项目/代理 KPI、6 个月营收图、待审批（批准/拒绝）、最近动态 |
| 商城 | 搜索框、分类筛选栏、排序（综合排名 / 最热销 / 最新 / 价格高到低 / 低到高）、销量、商品详情、收藏、购物车与结算 | 每件商品显示佣金、一键分享给客户 | 显示库存、新增 / 编辑商品 |
| 定制 | 按价目表分类点选功能、看参考起价并提交需求；右上角圆形按钮进入「我的需求」 | 同样按功能点选，代名下客户提交；右上角进入「客户需求」 | 需求收件箱：按状态筛选、发送报价、批准 / 拒绝 |
| 项目 | 状态筛选栏；项目卡片以背景填充宽度表示进度（平滑推进，完成后轻微提亮），显示名称、项目经理/代理、当前阶段、状态、截止日期；详情页含开始/截止日期、开发者·版本·大小、里程碑、联系项目经理 | 客户项目 + 佣金结算状态 | 全部项目、合同总额 |
| 我 | 订单、收藏、地址、发票 | 我的客户、佣金钱包、业绩、推荐码分享 | 用户、代理、商品管理、数据报表 |

首页右上角为通知中心（未读角标、全部已读），右下角悬浮圆形客服按钮。「我」顶部为可点击的个人卡片（头像、名称、邮箱、角色、会员），进入个人资料可更换头像、名称、邮箱、手机号和密码。

「我」页面另有：语言、外观（跟随系统 / 浅色 / 深色）、通知、帮助（邮件客服）、法律与支持（隐私政策、服务条款、账号删除说明、客服邮箱、STELLAR TECH STUDIO · SSM 202603215560）、退出登录、**删除账号**（应用内，调用 Edge Function `delete-account`）。

> 数据全部来自 Supabase 的 `so_*` 表（RLS 按角色隔离），生产代码里没有演示数据。
> 客户端是轻量 REST 封装，没有引入新依赖：iOS `Core/Supabase.swift` + `Core/Backend.swift`（会话存 Keychain），
> Android `data/SupabaseApi.kt` + `data/Backend.kt`（会话经 Android Keystore 加密后存私有 SharedPreferences，已排除备份）。
> `AppState`（iOS）/ `AppViewModel`（Android）持有页面状态。Android 截图测试用的假数据只在 `src/test`（`PreviewData.kt`）。

## 目录

```
shared/i18n/strings.tsv     三语文案唯一来源（key / en / zh-Hans / ms）
scripts/gen_i18n.py         生成 iOS String Catalog 与 Android strings.xml
ios/                        SwiftUI 工程（StellarOne.xcodeproj，备用 XcodeGen project.yml）
android/                    Gradle 工程（Kotlin DSL + 版本目录）
docs/screenshots/           Android 截图（Paparazzi 渲染）
```

## 运行

**iOS**（需 macOS + Xcode 16 及以上，推荐 Xcode 26）：打开 `ios/StellarOne.xcodeproj`，在 Signing & Capabilities 选择你的 Team，运行即可。
如工程无法打开，可用 XcodeGen 重新生成：

```bash
cd ios && xcodegen
```

**Android**（Android Studio 或命令行；首次用命令行时需在 `android/local.properties` 写 `sdk.dir=<Android SDK 路径>`，或设置 `ANDROID_HOME`，Android Studio 会自动生成）：

```bash
cd android && ./gradlew assembleDebug
```

## 支付（Stripe）

购物车「去结算」调用原生 Stripe PaymentSheet（iOS：`StripePaymentSheet` SPM 包；Android：`com.stripe:stripe-android`）。

流程：App（已登录，请求带用户 JWT）只把商品 sku 和数量发给 Supabase Edge Function `stripe-payment-sheet`（`supabase/functions/`）→ 函数按数据库 `so_products` 的价格计算应收金额（MYR，RM3,888 及以上商品收 50% 订金），创建 `pending_payment` 订单，再用 Stripe 密钥创建 PaymentIntent → App 弹出 Stripe 支付页（银行卡、FPX、GrabPay 等，以 Stripe 后台开启的为准）→ Stripe 回调 `stripe-webhook`（验签、幂等）把订单改为已付款、开发票、发通知、计提代理佣金。订单状态只由 webhook 修改，App 的支付回调不改单。

启用方法：在 Supabase › Edge Functions › Secrets 添加

| 名称 | 值 |
|---|---|
| `STRIPE_SECRET_KEY` | `sk_test_…`（上线时换成 `sk_live_…`） |
| `STRIPE_PUBLISHABLE_KEY` | `pk_test_…`（上线时换成 `pk_live_…`） |
| `STRIPE_WEBHOOK_SECRET` | `whsec_…`（Stripe Dashboard › Webhooks 新建 endpoint `…/functions/v1/stripe-webhook`，事件 `payment_intent.succeeded`、`payment_intent.payment_failed`、`charge.refunded`） |

商品页和购物车标注「价格已含税（目前不收 SST）」，RM3,000 及以下全款、RM3,888 及以上收 50% 订金（购物车显示「本次应付」）。支付成功后购物车清空、订单出现在「我 › 我的订单」，发票在「我 › 发票」。

未配置时，App 会提示「在线支付暂未开通」。密钥只保存在 Supabase，不进入 App 和代码仓库。商品价格只在数据库 `so_products` 里维护，函数不再有硬编码价格。

## 定制页：按功能点选

「定制」页按价目表（客户参考版）分 16 个类别，共 149 项功能：客户点进类别，每项都有三语说明和参考起价，点圆形按钮加入、移出需求。按页、按屏、按条、按小时计价的功能可以调数量。已选功能卡片显示一次性、每月、每年三项参考价，附「以正式报价单为准、第三方费用另计」的提示。之后填期望工期和补充说明，提交需求；代理可代名下客户提交。

- 价目数据：`shared/catalog/custom_features.json`。改价或改说明时先改这个文件，再运行 `python3 scripts/gen_custom_features_migration.py` 生成数据迁移（只新增）。已上线的价格要改，走管理员后台或新迁移。
- 数据库：`so_custom_feature_groups`、`so_custom_features`，任何人可读上架项，只有管理员能改。
- 提交时客户端只发功能 code 和数量。触发器 `so_price_custom_request` 按价目表重建需求单的功能快照（`items`），并重算参考价（`estimate_once_sen` / `estimate_monthly_sen` / `estimate_yearly_sen`）、服务类型和预算文字。客户端传来的名称、价格一律忽略。
- 原来的 AI 需求顾问已移除（App 入口、页面和 `custom-ai` 函数代码）。

## TestFlight

推送 `ios/` 下的改动会自动编译、签名并上传 TestFlight（`.github/workflows/ios-testflight.yml`，使用 `ASC_KEY_ID` / `ASC_ISSUER_ID` / `ASC_KEY_P8` 三个 Secret）。

## 修改文案

只编辑 `shared/i18n/strings.tsv`，然后：

```bash
python3 scripts/gen_i18n.py
```

## 截图测试（Android）

无需模拟器，在 JVM 上渲染 3 角色 × 5 页面 × 深浅色 × 三语：

```bash
cd android && ./gradlew recordPaparazziDebug   # 更新基准图
cd android && ./gradlew verifyPaparazziDebug   # 对比基准图
```

![Customer · 中文 · 浅色](docs/screenshots/android-customer-zh-light.png)
![Agent · English · 深色](docs/screenshots/android-agent-en-dark.png)
![Admin · Bahasa Melayu · 浅色](docs/screenshots/android-admin-ms-light.png)
![子页面 · 中文 · 浅色](docs/screenshots/android-pages-zh-light.png)
