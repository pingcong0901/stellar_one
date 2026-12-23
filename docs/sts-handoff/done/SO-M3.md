# SO-M3 完成记录

PR: 未提交（等老板确认推送分支）；目标分支 main
分支: claude/so-m3-custom-feature-catalog（基于 PR #7 的 claude/keen-hypatia-f38mqn）
来源: 老板在会话中直接指定（无 Issue / 任务单）：定制页改为按价目表点选功能，每项有说明，不再需要 AI。

## 结论
数据库、Android 已完成，测试全部通过。**iOS 未编译验证**（云端会话没有 Xcode）。新增的 `ios-build.yml` 会在分支推送后自动编译，合并前要先看它的结果。

## 做了什么
- **价目数据**：`shared/catalog/custom_features.json`，来自老板提供的《软件开发与科技服务价目表（客户参考版）》。
  - 共 16 个类别、149 项，每项有三语名称、三语一句话说明，价格为参考起价（标「起」）。
  - 计价单位：一次性，或按页、屏、条、小时、月、年。
  - 价目表里的「现成 SaaS 产品月费参考」（CRM Basic/Pro/Business 等）没有收录：它们是订阅套餐，不是定制功能。
- **数据库**（只新增，没有删除类操作）：
  - `20261222001300_so_custom_features.sql`：
    - 新表 `so_custom_feature_groups` 和 `so_custom_features`：开 RLS，任何人可读上架项，只有管理员能写，并收回 anon 的写权限。
    - `so_custom_requests` 新增 `items`（功能快照）、`estimate_once_sen` / `estimate_monthly_sen` / `estimate_yearly_sen`。
    - BEFORE INSERT/UPDATE 触发器 `so_price_custom_request`：只认客户端传来的 code + qty，按价目表重建快照，重算参考价、`service_type` 和 `budget_range`。不存在、已下架、重复、超过 60 项、数量越界或带小数都会报错。只改状态时，参考价保持不变。
  - `20261222001400_so_custom_features_catalog.sql`：由 `scripts/gen_custom_features_migration.py` 生成的价目数据（`on conflict do nothing`）。
- **App（iOS + Android）**：
  - 定制页改为：类别网格 → 类别页逐项浏览（名称、参考价、两行说明；点卡片看完整说明，点圆形按钮加入或移出）。
  - 「已选功能」卡片：按页、屏等计价的功能可以调数量；分开显示一次性、每月、每年参考价，附「以正式报价单为准、第三方费用另计」。
  - 表单还剩期望工期、补充说明（可选）和提交按钮；只要选了功能或写了说明就能提交。原来的服务类型、预算选择去掉了，由服务端按所选功能自动填写。
  - 需求卡片（我的需求、客户需求、管理员收件箱）显示所选功能和参考起价。
- **移除 AI 需求顾问**：
  - 删除双端 AI 页面和入口、`AIAdvisor` 数据层、`ai.*` 文案，以及 `supabase/functions/custom-ai` 和它在 `config.toml` 里的配置。
  - `so_ai_consultations`、`so_ai_messages` 表保留不动（删表属于删除类操作，需要老板批准）。
- **文案**：`shared/i18n/strings.tsv` 新增 29 个键、删除 19 个 `ai.*` 键。
- **CI**：新增 `.github/workflows/ios-build.yml`，推送 `claude/**` 分支时只编译 iOS，不签名、不上传、不用任何 Secret。默认分支不跑这个，仍由 TestFlight 流程负责。
- **文档**：README「定制页：按功能点选」一节替换原 AI 一节；项目笔记已更新。

## 怎么验证
- `scripts/test_supabase_local.sh`：**通过**，193 项 PASS / 0 失败（M1 + M2 + 新增 M3 21 项：价目完整、匿名可读不可写、客户改价不生效、伪造价格和数量被重算、月费年费分开、非法/重复/下架/越界被拒、只改状态不动参考价、新表开 RLS）。
- `cd android && ./gradlew assembleRelease verifyPaparazziDebug testDebugUnitTest`：**通过**。
  - 截图重新录制：新增 `feature_group`、`feature_selection`，删除 `ai_advisor`，共 72 张。
  - 已人工检查中文、马来文浅色和英文深色下的定制页、类别页、已选卡片和管理员收件箱。
- iOS：**未测试**（无法在云端编译），等分支推送后看 `iOS build check` 的结果。
- `deno check`：**未运行**（本会话没有 Deno）。本次只删除了 `custom-ai`，其他函数没有改。
- 与线上 Supabase 的联调：**未测试**（开发期不部署）。

## 新增依赖
- 无

## 遗留问题
1. 线上已部署的旧版 `custom-ai` 函数（老板 12-21 批准恢复项目时部署）需要在 `待上线` 时由老板批准删除。删除函数属于删除类操作。
2. 价格写进了公开仓库（`shared/catalog/custom_features.json` 和数据迁移）。价目表标明是「客户参考版」，App 里也对所有人显示。如果不希望公开，改为管理员在后台录入。
3. 这次改动叠在 PR #7 上，要等 PR #7 合并后再合并；或者把两者一起审。
