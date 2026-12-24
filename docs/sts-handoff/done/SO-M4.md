# SO-M4 完成记录

PR: https://github.com/pingcong0901/stellar_one/pull/12
分支: claude/so-m4-home-invoice-budget（包含 claude/home-title 的首页标题改动）

## 做了什么
- 首页：标题改为「首页」；客服按钮改 WhatsApp；顶部广告位常驻（无投放时显示默认广告）；广告下方显示当前项目进度卡，无项目时显示占位卡。
- 定制页：期望工期上方加预算区间（最低–最高 RM），管理员需求列表显示预算。
- 发票：点发票进入详情页，按马来西亚正式收据格式显示；右上角导出 PDF / 图片（iOS 另有打印）。
- 后端：订单付款成功后自动生成项目和里程碑，出现在「项目」页的全部 / 进行中。
- 迁移 `20261224000100_so_m4_order_projects_budget.sql`：新增函数和触发器、两个预算列和检查约束、grant execute。无删除类操作。

## 怎么验证
- `bash scripts/test_supabase_local.sh`：M1–M4 全部通过（新增 so_m4_test.sql）。
- `cd android && ./gradlew lintDebug testDebugUnitTest verifyPaparazziDebug assembleRelease`：通过；截图新增 receipt，首页截图已重录。
- iOS：云端无 Xcode，以 GitHub Actions iOS 编译检查结果为准。
- 真机导出 PDF / 分享面板：未测试。

## 新增依赖
- 无（Android FileProvider 属于已有的 androidx.core）。

## 遗留问题
- 收据缺公司地址、TIN、SST 状态，需老板提供。
- LHDN MyInvois 正式电子发票未接入。
- 迁移需先在线上执行，再发版。
