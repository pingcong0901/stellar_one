# SO-M2 完成记录

PR: https://github.com/pingcong0901/stellar_one/pull/7
分支: claude/keen-hypatia-f38mqn
来源: Issue #6（SO-M2：双端去 MockData 接真实 Supabase/Auth + 补齐 16 SKU 迁移与安全加固）

## 结论
三项交付都已完成：16 个 SKU 目录迁移、安全组 2 项加固、iOS + Android 双端去掉 MockData 接真实 Supabase Auth / `so_*` 表 / 支付 / AI。
数据库本地测试 172 项全部通过；Android Debug/Release 编译、单测、截图测试全部通过。
**iOS 未编译验证**：云端会话没有 Xcode，Swift 工具链下载也被网络策略拦截。iOS 代码已逐个核对接口，但合并前请老板在 Xcode 里 Build 一次（合并即触发 TestFlight 上传）。

另外补了一个 M1 遗漏：有归属代理的客户在 App 里无法提交定制需求（客户读不到自己的代理，插入策略又要求 agent_id 正确），新增迁移 `…001200` 由服务端补上。

## 做了什么

### 一、16 SKU 目录迁移
- 用 Issue 里的公开脱敏 JSON 运行 `scripts/gen_products_migration.py` 生成 `supabase/migrations/20261222001100_so_products_catalog.sql`（16 个 SKU，只做新增，**不含佣金比例**）。
- 生成脚本加了三项校验：`price_sen` 与 `price_myr` 必须一致、币种只能 MYR、只收录上架商品。全款 / 50% 订金按价格口径推导，与 JSON 里的 `deposit_ratio` 一致（不一致会报错）。
- JSON 里的 `delivery_days_min/max` 表里没有对应列，没写入；三语交付文案已写入 `delivery_zh/en/ms`。

### 二、安全组 2 项加固
1. `custom-ai`：`npm:@anthropic-ai/sdk` 锁定为 `@1.18.0`（发布满两周的版本）。顺便把免责声明里的隐私/条款链接改成 `https://www.stellartechstudio.com/legal/...`。
2. `stripe-webhook`：事件对象 `currency !== "myr"` 时记录错误并回 200 忽略，不改任何订单（避免 Stripe 无限重试）。

### 三、双端接真实后端（两端结构一致）
- **没有引入新依赖**：自写轻量 REST 封装（iOS URLSession / Android HttpURLConnection + org.json）。
  - iOS：`Core/Supabase.swift`（Auth、PostgREST、Edge Functions；会话存 Keychain，仅本机、首次解锁后可用）、`Core/Backend.swift`、`Core/AppState.swift`。
  - Android：`data/SupabaseApi.kt`、`data/Backend.kt`、`data/AppViewModel.kt`；会话存私有 SharedPreferences `stellar.auth`，并用 `res/xml/backup_rules.xml`、`data_extraction_rules.xml` 排除云备份和换机迁移。
  - Token 过期前 60 秒自动刷新；401 时刷新后重试一次；刷新失败自动退出登录。
- **生产代码零 MockData**：两端 `MockData` 已删除；Android 截图测试用的假数据移到 `app/src/test/.../PreviewData.kt`（不进 App）。
- **真实认证**：邮箱密码登录 / 注册（注册时带 `full_name`、`locale`）、邮箱验证提示、忘记密码、启动时恢复会话、退出登录（调用 `/auth/v1/logout`）。登录页的角色选择和「我 › 切换角色（演示）」都已去掉，角色只读 `so_profiles.role`。
- **应用内删除账号**：「我」最底部「删除账号」→ 二次确认 → 调用新的 Edge Function `supabase/functions/delete-account`（`verify_jwt = true`，必须带 `{confirm:"DELETE"}`，每用户 10 分钟 5 次）→ `so_prepare_account_deletion` + `auth.admin.deleteUser` → 本地清会话。有未结佣金的代理会提示先找财务。
- **个人资料**：姓名 / 手机写 `so_profiles`；改邮箱走 Supabase Auth（发确认邮件）；改密码先验证当前密码再更新。头像仍只存本机（按用户 id 区分）。
- **数据层全切 `so_*`**：
  - 商品：`so_products`（三语名称、按当前语言显示；价格从 `price_sen` 显示，无「起」）；详情页标注「价格已含税（目前不收 SST）」和「下单时全款 / 50% 订金启动」，有交付周期；代理/管理员额外读 `so_product_commissions` 显示佣金。
  - 广告位：`so_banners`（远程图片；没有广告位时不显示轮播）。
  - 购物车 / 收藏：`so_cart_items`、`so_favorites`（登录后从服务端加载，改动即同步）。购物车显示合计、「本次应付」（订金商品按 50%）和含税说明。
  - 订单 / 发票：新页面「我的订单」（`so_orders` + `so_order_items`）、「发票」（`so_invoices`，显示 STELLAR TECH STUDIO · SSM）。
  - 代理：新页面「佣金钱包」（`so_agent_commission_balances` + `so_commissions`）显示冷静期 / 可提现 / 已审批 / 已打款、每笔解锁日期、RM100 门槛和「满门槛请邮件财务申请」，没有任何自动打款。首页 KPI（本月佣金、客户数、线索、转化率）、推荐码来自真实数据。
  - 管理员：首页 KPI、近 6 个月营收图来自 `so_orders` 实收；待审批读 / 写 `so_approvals`（只记录批准/拒绝和审批人）；商品编辑写 `so_products` + `so_product_commissions`（价格落在 RM3,000–RM3,888 之间不能保存）。
  - 定制需求：`so_custom_requests`（客户为自己提交；代理从名下客户中选择，显示客户姓名）；AI 生成的需求带 `consultation_id`、`source = ai`。
  - 项目：`so_projects`；代理项目卡显示该订单的佣金。
  - 通知：`so_notifications`，按 `title_key/body_key` 取三语文案（新增 `notif_*` 8 个键）。
  - 售后 / 工单：数据库里还没有工单表（M1 没建），目前「帮助与客服」「联系项目经理」「客服按钮」都改为发邮件到 support@stellartechstudio.com。各角色数据隔离全部依赖 RLS（客户端不做角色过滤）。
- **支付**：结账调用 `stripe-payment-sheet`，带用户 JWT，只发 `sku + quantity`，不发金额/邮箱；支付成功后清空服务端购物车并刷新订单。
- **AI 顾问**：调用 `custom-ai`，带用户 JWT、`consultationId`（续写同一会话）、`disclaimerVersion`；页面顶部常驻 AI 免责声明（三语）。
- **合规外链与主体**：「我 › 法律与支持」：隐私政策、服务条款、账号删除说明、联系客服（support@stellartechstudio.com）、页脚 STELLAR TECH STUDIO · SSM 202603215560；登录页也有条款/隐私链接。
- **构建 / TestFlight**：iOS 工程用文件夹同步（Xcode 16 格式），新文件自动加入；没改 `project.yml`、Bundle ID、Team（77LZWATM28）、签名与 workflow。Android Release（R8 混淆）编译通过。
- 文案：只改 `shared/i18n/strings.tsv`（新增 77 个键，替换旧的 `ai.disclaimer`），已运行 `scripts/gen_i18n.py`。

### 数据库改动
| 迁移 | 内容 | 删除类操作 |
|---|---|---|
| `20261222001100_so_products_catalog` | 插入 16 个上架 SKU（`on conflict do nothing`） | 无 |
| `20261222001200_so_custom_request_agent_fill` | 新函数 `so_fill_custom_request_agent()`（security definer，收回客户端执行权）+ `so_custom_requests` BEFORE INSERT 触发器：客户本人提交且没填 agent_id 时补上 `so_agent_for(本人)` | 无 |

Edge Function：新增 `delete-account`（`supabase/config.toml` 已声明 `verify_jwt = true`）；修改 `custom-ai`、`stripe-webhook`。

## 怎么验证
- `scripts/test_supabase_local.sh`：**通过**，共 172 条 PASS、0 失败（M1 测试全部通过 + 新增 M2 测试 16 项：目录 16 个 SKU、全款/订金口径、无「起」、无佣金比例、anon 可读商品不可读佣金、客户不填 agent_id 提交成功且补对代理、冒挂其他代理仍被拒、代理能读名下客户姓名、读不到非名下）。本地 PostgreSQL 16。
- `deno check supabase/functions/*/index.ts`（含新的 delete-account）：**通过**（Deno 2.1.4）。
- `deno test supabase/functions/stripe-webhook/signature_test.ts`：**通过** 6/6。
- Android（本会话临时安装 SDK 35）：`./gradlew assembleRelease verifyPaparazziDebug`：**通过**；单测 `ModelsTest` 4/4（订金应付、角色回退、分类/订单状态编码）；截图测试 72 张已重新录制并校验通过（新增「我的订单」「佣金钱包」两组）。
- iOS：**未测试（无法编译）**，原因见结论。
- 未测试：与线上 Supabase / Stripe / Anthropic 的端到端联调（开发期不部署、不写线上）。上线后建议用测试账号走一遍：注册 → 验证邮箱 → 登录 → 加购 → Stripe 测试卡支付 → 订单/发票/通知出现 → 删除账号。

## 新增依赖
- 无（客户端没有新增 SDK；`@anthropic-ai/sdk` 只是从不锁版本改为锁定 `1.18.0`）。

## 遗留问题
1. **iOS 需在 Xcode 里编译一次再合并**（合并即上传 TestFlight）。
2. **上线顺序**（Issue 第四节）：迁移 `…001100`、`…001200` 可以随 M1 的 10 个迁移先上；`stripe-payment-sheet`、`stripe-webhook`、`custom-ai`、**`delete-account`** 四个函数等本 PR 合并、双端新包就绪后一起部署。部署前确认 `STRIPE_WEBHOOK_SECRET` 已设置。
3. Supabase Auth 设置需老板在控制台确认：邮箱验证开启时，注册后要点邮件链接才能登录；邮件里的跳转地址（Site URL / Redirect URLs）需指向官网页面。
4. 数据库里没有工单表，「售后/工单」目前走客服邮件；需要 App 内工单时另开任务建表。
5. 代理「申请提现」目前是满门槛后提示邮件财务（客户端不能写 `so_approvals`）；需要 App 内申请时要加一个服务端函数。
6. 代理不能写 `so_leads`（M1 策略只给管理员），首页「新增线索」仍跳到定制页。
7. 管理员的「用户管理 / 代理管理 / 数据报表」、客户「地址」、代理「我的客户 / 业绩」仍是「即将上线」页。
8. 分享链接改为官网（目录 `https://www.stellartechstudio.com`，推荐码 `…/?ref=<推荐码>`）；官网是否已支持 `ref` 参数需确认。
9. `docs/screenshots/` 里 README 用的 4 张拼图没有重新生成（截图测试基准图已更新）。
