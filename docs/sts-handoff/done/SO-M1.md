# SO-M1 完成记录

PR: https://github.com/pingcong0901/stellar_one/pull/5
分支: claude/so-m1-supabase-backend
来源: Issue #4（SO-M1 真实后端与权限）

## 结论
数据库（10 个迁移）、RLS、服务端函数、三个 Edge Function 已完成，本地按顺序执行全部迁移无报错，权限矩阵越权负测与财务逻辑测试 157 项全部通过。
**一项未完成：16 个标准 SKU 的商品数据**——Issue 引用的内部定稿 `m1-products-seed.json` 不在仓库里，也没有附在 Issue 中，按规范不能猜价格。已提供生成脚本，拿到 JSON 后一条命令生成迁移（见「遗留问题 1」）。

## 做了什么

### 数据库（`supabase/migrations/`，全部 `so_` 前缀，public schema）
| 迁移 | 内容 |
|---|---|
| `20261222000100_so_profiles_roles` | `so_profiles`；注册触发器（`auth.users` → profile，角色固定 customer，忽略 metadata 里的 role）；防提权触发器（非管理员改 role / 会员等级 / deleted_at 直接报错）；角色判断函数 `so_is_admin()` / `so_is_agent()`（security definer，读 so_profiles，不用 user_metadata） |
| `…0200_so_agents` | `so_agent_profiles`（推荐码、状态）、`so_agent_customers`（一个客户只归属一个代理）、`so_leads`、`so_approvals`；`so_is_agent_of()`（代理被停用即失去名下数据读取权） |
| `…0300_so_catalog` | `so_product_categories`（写入 website/system/ai/service 4 个分类）、`so_products`（三语、`price_sen` 含税、`deposit_ratio` 只能 1.00/0.50、`billing_type`、`cover_url`、库存/销量/排序）、`so_product_commissions`（5%–10%，仅代理/管理员可读，**不写比例数值**）、`so_banners` |
| `…0400_so_commerce` | `so_cart_items`（1–99）、`so_favorites`、`so_addresses`、`so_orders`（含税前/税率/税额/含税标记、`payment_stage`、`balance_payment_method`、`payment_intent_id` 唯一、`stripe_fee_myr`、`net_amount_myr`）、`so_order_items`（名称/单价/收款比例快照）、`so_invoices`（`invoice_no` 唯一、抬头固定 STELLAR TECH STUDIO / SSM / support 邮箱）；订单与发票的金额字段连管理员也不能改（触发器） |
| `…0500_so_custom_ai_quotes` | `so_custom_requests`、`so_ai_consultations`、`so_ai_messages`、`so_quotations`（客户/代理只看 sent 及之后状态） |
| `…0600_so_projects` | `so_projects`、`so_project_milestones`（`payment_ratio` 50/30/20） |
| `…0700_so_commissions` | `so_commissions`（计佣基数、比例、冷静期 `cooling_off_until`、`payout_threshold_sen` 默认 10000、审批人/时间、转账参考号、冲回原因）；状态只能 available→approved→paid，金额字段只读；视图 `so_agent_commission_balances`（可提现汇总，达门槛才 `can_request_payout`） |
| `…0800_so_notifications_infra` | `so_notifications`（只存 i18n key + 参数；用户只能改已读）、`so_stripe_events`（幂等）、`so_rate_limits`（限流），后两张表客户端完全无权限 |
| `…0900_so_server_functions` | 只授权 service_role 的函数：`so_create_order`（按数据库价格计算、校验上架/库存/数量/重复）、`so_attach_payment_intent`、`so_mark_order_failed`、`so_apply_payment_succeeded` / `so_apply_payment_failed` / `so_apply_charge_refunded`（事件登记与改单同一事务）、`so_release_commissions`（冷静期满解锁）、`so_rate_limit_hit`、`so_ai_record_turn` |
| `…1000_so_account_deletion` | `so_prepare_account_deletion`（删除账号设计：清购物车/收藏/地址/AI 会话/通知，脱敏 profile，取消待支付订单；有未结佣金的代理拒绝删除）；收回内部函数的 RPC 权限 |

财务口径落地方式：
- 应收 = Σ(price_sen × 数量 × deposit_ratio)，sen 取整；含 50% 商品的订单 `payment_stage = deposit_50`，支付后为 `partially_paid`。
- 佣金按**本期实收**分摊到每个商品 → 按比例扣 Stripe 通道费 → 除以 (1+税率) 得不含税净额 → × 比例。订金单只按订金实收计佣，尾款/里程碑付款各自再生成一条（`source_type = milestone_payment`）。
- 每条佣金 `cooling_off_until = 实收时间 + 14 天`；部分退款按剩余比例下调未结算佣金，全额退款冲回（`reversed`）；已审批/已打款的佣金不自动追回，生成 `so_approvals(kind=refund)` 交财务。
- 没有任何自动打款逻辑。

### Edge Functions
- `stripe-payment-sheet`：`verify_jwt = true`；用 token 取用户（未登录 401）；每用户每分钟 10 次（429）；只转发 sku + 数量，忽略金额/价格/userId；先建 `pending_payment` 订单再建 PaymentIntent（`description` 写明「线下/外部交付的软件开发与技术服务」，metadata 写订单号/订单 id/用户 id）；回写 `payment_intent_id`；Stripe 失败把订单标 `failed`。返回结构保留 `paymentIntent`/`publishableKey`/`amount`/`currency`，新增 `orderId`/`orderNo`/`paymentStage`；400/405/503 行为保留；`PRICES` 已删除。商品 id 字段兼容旧的 `id`。
- `stripe-webhook`（新增）：`verify_jwt = false`，自写 HMAC-SHA256 验签（5 分钟时间窗，防重放），不通过 400；只处理 metadata `app=stellar_one` 的 PaymentIntent；`succeeded` 时向 Stripe 读 balance transaction 拿通道费（暂时没有就返回 503 让 Stripe 重试，避免按毛额计佣）；幂等靠 `so_stripe_events`。
- `custom-ai`：`verify_jwt = true`，未登录 401，每用户 10 分钟 30 次；对话和 brief 写入 `so_ai_consultations`/`so_ai_messages`（请求可带 `consultationId` 续写、`disclaimerVersion` 记录用户已确认 AI 提示）；系统提示词删除旧演示商品与价格，改为读取已上架商品名称（不带价格），明确禁止报价/承诺工期；返回附带 `consultationId` 和 `disclaimer`（provider=anthropic、隐私/条款外链）。原有输入校验（1–40 条、≤4000 字、角色交替、503）保留。
- `supabase/config.toml` 写明三个函数的 JWT 设置；`_shared/supabase.ts` 放鉴权、限流公共代码。

### 仓库卫生
- `.gitignore` 补齐 `.env*`、`*.p8`/`*.p12`/`*.jks`/`*.pem`/`*.key`、`local.properties`、Google/Firebase 配置、`supabase/.temp` 等；新增 `supabase/functions/.env.example`（只有变量名）。
- 全仓扫描：无私钥、Stripe secret key、Anthropic key、service_role key、`.env` 文件。仓库里唯一的 JWT 是 iOS/Android 里已有的 Supabase **anon key**（公开设计，靠 RLS 保护，非本次新增）。

### 其他
- `supabase/seed/seed.sql`：5 个 `example.com` 演示账号（管理员、2 代理、2 客户）、代理归属、广告位。不含商品和真实资料。
- `scripts/test_supabase_local.sh` + `supabase/tests/`：本地临时 Postgres 跑全部迁移、seed 和测试。
- `scripts/gen_products_migration.py`：商品定稿 JSON → 商品目录迁移（自动校验 16 个、无「起」字、按价格推导全款/50% 订金）。

## 怎么验证
- `scripts/test_supabase_local.sh`（需要本机 PostgreSQL 15+；用 `supabase/tests/supabase_stub.sql` 模拟 Supabase 的 anon/authenticated/service_role、`auth.users`、`auth.uid()` 和默认授权）
  - 测试结果：**通过**，157 项 PASS，0 失败（2026-12-22 本地 PostgreSQL 16）。
- `deno test supabase/functions/stripe-webhook/signature_test.ts`：**通过** 6/6（Deno 2.9.9）。
- `deno check supabase/functions/*/index.ts`：**通过**（类型检查）。
- 商品生成脚本：用 16 个虚构商品生成迁移并在本地库执行，**通过**（生成文件未提交）。
- 未测试：Edge Function 对真实 Stripe / Anthropic / 线上 Supabase 的端到端调用（开发期不部署、不写线上）。建议 `待上线` 后用 Stripe 测试模式 + `stripe trigger payment_intent.succeeded` 验证 webhook。

### 越权负测明细（全部被拒绝）
| 角色 | 被拒绝的操作 |
|---|---|
| anon | 读佣金比例、profiles、订单、发票、购物车、需求、报价、AI 会话、项目、佣金、线索、推荐码、通知、审批、Stripe 事件；改价/新增商品；提交需求；调用下单函数；查询他人角色。（只能读已上架商品、启用广告位、分类） |
| 客户 | 改自己 role（提权）/会员等级；改他人 profile；读佣金比例/下架商品；改商品价格；写/删他人购物车；购物车数量 >99；改他人地址；改订单金额/状态、直接建订单、删订单；改发票；调用下单函数、伪造支付成功；替他人提交需求、提交时自定状态、冒挂其他代理；改需求状态；读草稿报价、改报价；直接写 AI 消息；改项目进度；读佣金/线索/推荐码/审批；改通知内容、自建通知；读 Stripe 事件/限流表；给自己建代理档案、给自己挂代理 |
| 代理 | 改佣金比例；改名下客户 profile；自升管理员；读非名下客户订单/项目；改订单；读客户购物车/地址/AI 会话；为非名下客户提交需求；改佣金金额、自批佣金；改推荐码；抢别人的客户；读审批；读其他代理佣金；**被停用后**读名下客户订单 |
| 管理员 | 改订单金额（只能改状态/尾款方式）；佣金跳过 available 直接打款；不填转账参考号标记已打款 |

财务测试：订金单应收、合同总额、税率 0、代理归属；下架/数量 0/小数/重复 sku 下单被拒且整单回滚；支付成功幂等（同 event 重投、换 event 重投都不重复改单/开票/通知）；通道费与净额；佣金按实收净额计提（订金单不按合同额）；14 天冷静期解锁；失败与退款幂等；部分退款下调、全额退款冲回；限流；AI 会话落库及不能写他人会话；删除账号后个人数据清空、订单发票保留；结构检查（全部 so_ 表开 RLS、无无条件放行策略、无 sts_ 对象）。

## 新增依赖
- `npm:@supabase/supabase-js@2.49.4`（Edge Function 内用 service_role 访问数据库、校验用户 token）
- Stripe 验签自己实现（WebCrypto），**没有**引入 Stripe SDK。

## Secrets / 配置核查
- 线上 Edge Function 现状（只读查询）：`stripe-payment-sheet`、`custom-ai` 已部署且 `verify_jwt = true`；线上还没有任何 `so_` 表，迁移记录里只有 `sts_` 迁移。
- 无法核查：开发会话没有列出 Edge Function Secrets 的工具，GitHub Actions Secrets 接口也被代理拒绝。已知已在使用：`STRIPE_SECRET_KEY`、`STRIPE_PUBLISHABLE_KEY`、`ANTHROPIC_API_KEY`（Edge）与 `ASC_KEY_ID`/`ASC_ISSUER_ID`/`ASC_KEY_P8`（GitHub）。
- **确实缺失、需要老板配置的只有：**
  1. Supabase Edge Function Secret `STRIPE_WEBHOOK_SECRET`（`whsec_…`）。
  2. Stripe Dashboard 新建 webhook endpoint：`https://ujmetvuyevkcutzkxhuw.supabase.co/functions/v1/stripe-webhook`，事件勾选 `payment_intent.succeeded`、`payment_intent.payment_failed`、`charge.refunded`，然后把生成的 `whsec_…` 填到上面的 Secret。

## 遗留问题
1. **商品数据（阻塞「16 个 SKU」验收项）**：请把 `m1-products-seed.json` 提交到仓库或贴进 Issue #4，之后运行
   `python3 scripts/gen_products_migration.py <json路径>` 生成 `20261222001100_so_products_catalog.sql`。字段要求见脚本开头说明；价格在 RM3,000–RM3,888 之间的商品口径未定义，脚本会报错。
2. 佣金比例数值不进仓库：上线后由管理员在后台写 `so_product_commissions`；没配置比例的 SKU 不产生佣金。
3. `so_release_commissions()` 需要每日执行：上线时可用 pg_cron 或定时 Edge Function，等老板决定。
4. 通知 i18n key 已在数据里使用，M2 需要加入 `shared/i18n/strings.tsv`：`notif_order_paid_title/body`、`notif_payment_failed_title/body`、`notif_order_refunded_title/body`、`notif_commission_pending_title/body`（参数 `order_no`、`amount_sen`、`currency`）。本次不改 strings.tsv，避免合并时触发 TestFlight。
5. 删除账号：M2 需要新建 `delete-account` 函数，依次调用 `so_prepare_account_deletion(uid)` 和 `auth.admin.deleteUser(uid)`。
6. 订金单的尾款/里程碑付款（`milestone_30`/`final_20`）表结构和佣金逻辑已就绪，但还没有创建尾款单的接口，M2/M3 再定支付入口。
7. 风险提示：双端内置的 anon key 可以访问整个共用项目。`so_` 表都有 RLS；`sts_` 表按规定未查看，是否都开了 RLS 需 STS 团队确认（`待上线` 时的 security advisor 也会报出来）。
8. **上线时机**：现有双端还是演示登录（只带 anon key）、商品 id 是旧的 `pos`/`crm` 等。M1 的 `stripe-payment-sheet` 和 `custom-ai` 一旦部署，现有 TestFlight 版本的结算和 AI 顾问会返回 401 / `invalid_item`。建议迁移可以先上线，这两个函数等 M2 客户端接好真实登录后再一起部署（或接受这段时间结算与 AI 顾问不可用）。
