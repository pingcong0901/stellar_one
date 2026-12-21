-- SO-M2 · 11 商品目录：16 个标准 MYR SKU（由 scripts/gen_products_migration.py 从商品定稿生成，勿手改）
-- 展示价为含税价（目前无 SST）；RM3,000 及以下全款，RM3,888 及以上收 50% 启动订金。
-- 只做新增：已存在的 sku 不覆盖（之后改价走管理员后台或新迁移）。

insert into public.so_products (
  sku, category, name_zh, name_en, name_ms, summary_zh, summary_en, summary_ms,
  price_sen, billing_type, deposit_ratio, delivery_zh, delivery_en, delivery_ms, stock, rank, cover_url
) values
  ('web-starter', 'website', 'Website Starter 企业入门网站配套', 'Website Starter Package', 'Pakej Laman Web Permulaan', '', '', '', 188800, 'one_time', 1.00, '5–7 个工作日', '5–7 business days', '5–7 hari bekerja', 999, 1, null),
  ('web-business', 'website', 'Business Website 标准企业官网配套', 'Business Website Package', 'Pakej Laman Web Perniagaan', '', '', '', 288800, 'one_time', 1.00, '7–10 个工作日', '7–10 business days', '7–10 hari bekerja', 999, 2, null),
  ('web-booking', 'website', '预约网站标准版', 'Booking Website', 'Laman Web Tempahan', '', '', '', 288800, 'one_time', 1.00, '10–14 个工作日', '10–14 business days', '10–14 hari bekerja', 999, 5, null),
  ('web-ecommerce', 'website', 'E-commerce Starter 电商网站配套', 'E-commerce Starter Package', 'Pakej E-Dagang Permulaan', '', '', '', 388800, 'one_time', 0.50, '12–16 个工作日', '12–16 business days', '12–16 hari bekerja', 999, 4, null),
  ('web-premium', 'website', 'Premium Website 高级企业官网配套', 'Premium Website Package', 'Pakej Laman Web Premium', '', '', '', 488800, 'one_time', 0.50, '14–18 个工作日', '14–18 business days', '14–18 hari bekerja', 999, 8, null),
  ('sys-crm', 'system', 'CRM 客户管理系统', 'Customer Management (CRM)', 'Sistem Pengurusan Pelanggan (CRM)', '', '', '', 388800, 'one_time', 0.50, '14–21 个工作日', '14–21 business days', '14–21 hari bekerja', 999, 6, null),
  ('sys-inventory', 'system', '库存管理系统', 'Inventory Management System', 'Sistem Pengurusan Inventori', '', '', '', 388800, 'one_time', 0.50, '14–21 个工作日', '14–21 business days', '14–21 hari bekerja', 999, 9, null),
  ('sys-restaurant', 'system', 'Restaurant Digital 餐饮数字化配套', 'Restaurant Digital Package', 'Pakej Digital Restoran', '', '', '', 588800, 'one_time', 0.50, '18–25 个工作日', '18–25 business days', '18–25 hari bekerja', 999, 7, null),
  ('app-starter', 'system', 'Mobile App Starter 手机应用入门配套', 'Mobile App Starter Package', 'Pakej Aplikasi Mudah Alih Permulaan', '', '', '', 688800, 'one_time', 0.50, '21–30 个工作日', '21–30 business days', '21–30 hari bekerja', 999, 10, null),
  ('ai-faq-bot', 'ai', '常见问题智能问答机器人', 'AI FAQ Chatbot', 'Bot Soal Jawab Pintar AI', '', '', '', 88800, 'one_time', 1.00, '3–5 个工作日', '3–5 business days', '3–5 hari bekerja', 999, 11, null),
  ('ai-web-cs', 'ai', 'AI 网站客服', 'AI Website Customer Service', 'Khidmat Pelanggan AI Laman Web', '', '', '', 158800, 'one_time', 1.00, '5–7 个工作日', '5–7 business days', '5–7 hari bekerja', 999, 12, null),
  ('ai-whatsapp-cs', 'ai', 'WhatsApp AI 客服配套', 'WhatsApp AI Customer Service Package', 'Pakej Khidmat Pelanggan AI WhatsApp', '', '', '', 288800, 'one_time', 1.00, '7–10 个工作日', '7–10 business days', '7–10 hari bekerja', 999, 3, null),
  ('ai-booking', 'ai', 'AI 自动预约系统', 'AI Auto Booking System', 'Sistem Tempahan Automatik AI', '', '', '', 388800, 'one_time', 0.50, '10–14 个工作日', '10–14 business days', '10–14 hari bekerja', 999, 13, null),
  ('svc-brand-visual', 'service', '品牌视觉设计', 'Brand Visual Design', 'Reka Bentuk Visual Jenama', '', '', '', 68800, 'one_time', 1.00, '5–7 个工作日', '5–7 business days', '5–7 hari bekerja', 999, 14, null),
  ('svc-cloud-setup', 'service', 'Cloud Server Setup 云服务器部署配套', 'Cloud Server Setup Package', 'Pakej Pemasangan Pelayan Awan', '', '', '', 68800, 'one_time', 1.00, '1–3 个工作日', '1–3 business days', '1–3 hari bekerja', 999, 15, null),
  ('svc-care-system', 'service', '商业系统年度维护', 'Annual Business System Care', 'Penyelenggaraan Tahunan Sistem Perniagaan', '', '', '', 120000, 'yearly', 1.00, '年度服务（365 天）', 'Annual service (365 days)', 'Perkhidmatan tahunan (365 hari)', 999, 16, null)
on conflict (sku) do nothing;
