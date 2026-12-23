# QA 自测报告

- 日期：2026-12-23
- 分支 / 提交：`claude/docs-delivery` @ ff55893（基于 UI-001 → SEC-001 → SO-M3）
- 执行人：Claude Code（开发自测，不代替 STS 团队测试）

## 结论
数据库测试、Android 构建、单元测试、截图测试、lint 都已通过，没有发现密钥泄露。自测中发现 2 个严重 bug：Android 8–13 加载商品时崩溃（已修复）；**线上数据库没有给 App 和服务器函数授权读写 so_ 表，App 登录后读不到任何数据**（修复迁移见 PR #11，待老板批准在线上执行）。iOS 编译检查已通过，但，**没有在真机或模拟器上走查**。

## 检查项

| # | 检查 | 方法 | 结果 |
|---|---|---|---|
| 1 | 干净安装与构建 | 全新 clone → `assembleDebug` | ⚠️ 通过，但需先配置 `local.properties`（README 原来没写，已补） |
| 2 | Android Release 构建 | `assembleRelease`（开启混淆和资源压缩） | ✅ 通过 |
| 3 | Android lint | `lintDebug` | ✅ 修复后 0 错误；73 条警告（41 条未用资源等，不影响功能，见遗留问题） |
| 4 | Android 单元测试 | `testDebugUnitTest` | ✅ 通过 |
| 5 | Android 截图测试（三语 × 深浅色） | `verifyPaparazziDebug`；人工查看新增的 feature_detail、product_editor | ✅ 通过 |
| 6 | iOS 编译 | GitHub Actions `iOS build check` | ✅ UI-001（e22817a）编译通过；SO-M3 已通过并上传 TestFlight build 9.1 |
| 7 | 三语文案一致 | 重新运行 `gen_i18n.py`，确认生成文件无差异 | ✅ 无差异 |
| 8 | 数据库迁移 + RLS | `scripts/test_supabase_local.sh`（本地 PostgreSQL，从零执行全部迁移） | ✅ 193 项全部通过，含「新表都开了 RLS」、跨角色读写隔离、佣金冷静期、价格校验 |
| 9 | 线上迁移记录 | Supabase `list_migrations`（之前上线时） | ✅ 14 个 so_ 迁移已执行 |
| 10 | 线上安全 advisor | `get_advisors`（之前上线时） | ✅ 无新增问题 |
| 11 | 线上接口权限（未登录调用函数和表） | curl + 只读查询 information_schema / pg_default_acl | ⚠️ 未登录：函数返回 401、表返回 42501（符合预期）；但发现已登录用户和 service_role 也没有表权限 → B5 |
| 12 | 密钥扫描 | 全仓库搜 Stripe、Anthropic、AWS、GitHub 密钥格式，私钥文件，`.env` | ✅ 无；仓库内唯一 JWT 是 anon 公钥（role=anon） |
| 13 | 本地存储安全 | 代码审阅 | ✅ iOS Keychain；Android Keystore 加密（SEC-001）；两端都排除备份 |
| 14 | 依赖 | 代码审阅 | ✅ 只有 Stripe SDK（iOS 27.x、Android 22.8.1），没有分析或广告 SDK |
| 15 | 用户流程走查（注册→下单→支付→删除账号） | 需要模拟器或真机 | ❌ 未测试：云端没有模拟器 |
| 16 | 表单边界 | 代码审阅 | ✅ 商品编辑：SKU 格式、价格区间（RM3,000–3,888 之间不允许）、佣金 5–10%、名称不能含「起」；需求说明截断到 8000 字；服务端有同样的约束和 RLS |
| 17 | 弹窗规则 | 代码审阅 | ✅ UI-001 后弹窗只剩提示和确认 |

## 发现的 bug

| # | 严重度 | 问题 | 状态 |
|---|---|---|---|
| B1 | **严重** | Android：`LocalDate.ofInstant` 需要 API 34，在 Android 8–13 上加载商品、订单时崩溃 | ✅ 已修复（ff55893） |
| B2 | 低 | Android：`remember` 返回 Unit（lint 错误，不影响功能） | ✅ 已修复（ff55893） |
| B3 | 低 | README 没写命令行构建需要 Android SDK 路径；会话存储的描述已过时 | ✅ 已修复（ff55893） |
| B5 | **严重** | 线上：so_ 表对 anon/authenticated/service_role 没有增删改查权限（线上默认授权与本地测试桩不同），App 读不到数据、支付和删除账号函数会失败 | 修复迁移已写（PR #11），本地验证通过；**待老板批准后在线上执行** |
| B4 | 低 | Android 商品编辑页：输入框填好后看不到字段名（占位文字消失） | 未修，记入遗留问题 |

## 遗留问题
1. iOS 需要真机或 TestFlight 走查：注册、购物车结算（Stripe 测试卡）、定制提交、删除账号。
2. 线上执行 PR #11 的授权迁移后，登录 App 确认商品、定制价目能显示。
3. Stripe webhook 和 `STRIPE_WEBHOOK_SECRET` 未配置，付款后订单不会变成已付款。
4. lint 警告：41 条未用资源、6 条建议用 plurals、3 条字符串格式参数数量不一致（ad_pos_badge、shop_pay_deposit：英文里的 `%` 被识别成格式符），可另开任务清理。
5. 隐私政策、用户协议是草稿，需律师复核后发布到 App 内链接的网址。
