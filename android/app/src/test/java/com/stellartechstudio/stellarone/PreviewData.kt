package com.stellartechstudio.stellarone

import com.stellartechstudio.stellarone.data.Approval
import com.stellartechstudio.stellarone.data.ApprovalKind
import com.stellartechstudio.stellarone.data.Commission
import com.stellartechstudio.stellarone.data.CommissionBalance
import com.stellartechstudio.stellarone.data.CommissionStatus
import com.stellartechstudio.stellarone.data.CustomRequest
import com.stellartechstudio.stellarone.data.CustomFeature
import com.stellartechstudio.stellarone.data.FeatureGroup
import com.stellartechstudio.stellarone.data.FeatureUnit
import com.stellartechstudio.stellarone.data.RequestItem
import com.stellartechstudio.stellarone.data.Lead
import com.stellartechstudio.stellarone.data.LeadTemperature
import com.stellartechstudio.stellarone.data.Localized
import com.stellartechstudio.stellarone.data.Order
import com.stellartechstudio.stellarone.data.OrderItem
import com.stellartechstudio.stellarone.data.OrderStatus
import com.stellartechstudio.stellarone.data.Product
import com.stellartechstudio.stellarone.data.ProductCategory
import com.stellartechstudio.stellarone.data.Project
import com.stellartechstudio.stellarone.data.ProjectStage
import com.stellartechstudio.stellarone.data.ProjectStatus
import com.stellartechstudio.stellarone.data.RequestStatus
import com.stellartechstudio.stellarone.data.Role
import com.stellartechstudio.stellarone.data.ServiceType
import com.stellartechstudio.stellarone.data.UserProfile
import java.time.Instant
import java.time.LocalDate

/**
 * Fixtures for Paparazzi screenshots only (test source set — never compiled into the app).
 * Products mirror the public catalog migration; people and projects are fictional (example.com).
 */
object PreviewData {
    private fun day(offset: Long): LocalDate = LocalDate.now().plusDays(offset)

    val products = listOf(
        Product("web-starter", Localized("Website Starter 企业入门网站配套", "Website Starter Package", "Pakej Laman Web Permulaan"), ProductCategory.WEBSITE, 188_800, rank = 1, commissionRate = 0.08, stock = 999,
            deliveries = Localized("5–7 个工作日", "5–7 business days", "5–7 hari bekerja")),
        Product("web-business", Localized("Business Website 标准企业官网配套", "Business Website Package", "Pakej Laman Web Perniagaan"), ProductCategory.WEBSITE, 288_800, rank = 2, commissionRate = 0.08, stock = 999),
        Product("ai-whatsapp-cs", Localized("WhatsApp AI 客服配套", "WhatsApp AI Customer Service Package", "Pakej Khidmat Pelanggan AI WhatsApp"), ProductCategory.AI, 288_800, rank = 3, commissionRate = 0.1, stock = 999),
        Product("web-ecommerce", Localized("E-commerce Starter 电商网站配套", "E-commerce Starter Package", "Pakej E-Dagang Permulaan"), ProductCategory.WEBSITE, 388_800, depositRatio = 0.5, rank = 4, commissionRate = 0.08, stock = 999),
        Product("sys-crm", Localized("CRM 客户管理系统", "Customer Management (CRM)", "Sistem Pengurusan Pelanggan (CRM)"), ProductCategory.SYSTEM, 388_800, depositRatio = 0.5, rank = 6, commissionRate = 0.06, stock = 999),
        Product("svc-care-system", Localized("商业系统年度维护", "Annual Business System Care", "Penyelenggaraan Tahunan Sistem Perniagaan"), ProductCategory.SERVICE, 120_000, yearly = true, rank = 16, commissionRate = 0.05, stock = 999),
    )

    val projects = listOf(
        Project("p1", "Kopi Lane Ordering App", client = null, agent = null, manager = null, value = 6888.0, stage = ProjectStage.DEVELOPMENT, progress = 0.62f,
            status = ProjectStatus.IN_PROGRESS, due = day(62), start = day(-48), version = "0.8.3"),
        Project("p2", "Nova Clinic Website", client = null, agent = null, manager = null, value = 2888.0, stage = ProjectStage.TESTING, progress = 0.9f,
            status = ProjectStatus.REVIEW, due = day(9), start = day(-75), version = "1.0.0-rc2"),
        Project("p3", "Lumi Beauty Store", client = null, agent = null, manager = null, value = 3888.0, stage = ProjectStage.LAUNCH, progress = 1f,
            status = ProjectStatus.COMPLETED, due = day(-20), start = day(-140), version = "1.0.0", commission = 120.0, commissionPaid = true),
    )

    /** Subset of shared/catalog/custom_features.json (all groups, a few features). */
    val featureGroups = listOf(
        FeatureGroup("web", ServiceType.WEB, Localized("网站开发", "Website Development", "Pembangunan Laman Web")),
        FeatureGroup("web-addon", ServiceType.WEB, Localized("网站功能与附加开发", "Website Features & Add-ons", "Ciri & Tambahan Laman Web")),
        FeatureGroup("system", ServiceType.SYSTEM, Localized("商业管理系统", "Business Management Systems", "Sistem Pengurusan Perniagaan")),
        FeatureGroup("app", ServiceType.APP, Localized("手机应用开发", "Mobile App Development", "Pembangunan Aplikasi Mudah Alih")),
        FeatureGroup("app-addon", ServiceType.APP, Localized("手机应用附加功能", "Mobile App Add-ons", "Tambahan Aplikasi Mudah Alih")),
        FeatureGroup("desktop", ServiceType.SYSTEM, Localized("Windows 与 macOS 桌面软件", "Windows & macOS Desktop Software", "Perisian Desktop Windows & macOS")),
        FeatureGroup("ai", ServiceType.SYSTEM, Localized("AI Agent 与人工智能自动化", "AI Agents & Automation", "Ejen AI & Automasi")),
        FeatureGroup("openclaw", ServiceType.SYSTEM, Localized("OpenClaw 部署与整合", "OpenClaw Deployment & Integration", "Penggunaan & Integrasi OpenClaw")),
        FeatureGroup("saas", ServiceType.SYSTEM, Localized("SaaS 软件与订阅平台开发", "SaaS & Subscription Platforms", "Platform SaaS & Langganan")),
        FeatureGroup("design", ServiceType.DESIGN, Localized("UI／UX、平面与品牌设计", "UI/UX, Graphic & Brand Design", "Reka Bentuk UI/UX, Grafik & Jenama")),
        FeatureGroup("marketing", ServiceType.DESIGN, Localized("数字营销与 SEO", "Digital Marketing & SEO", "Pemasaran Digital & SEO")),
        FeatureGroup("cloud", ServiceType.SYSTEM, Localized("云服务器与 Hosting", "Cloud Servers & Hosting", "Pelayan Awan & Hosting")),
        FeatureGroup("care", ServiceType.SYSTEM, Localized("软件维护与技术支援", "Maintenance & Support", "Penyelenggaraan & Sokongan")),
        FeatureGroup("integration", ServiceType.SYSTEM, Localized("API 与第三方整合", "API & Third-party Integration", "Integrasi API & Pihak Ketiga")),
        FeatureGroup("consulting", ServiceType.SYSTEM, Localized("技术咨询与培训", "Consulting & Training", "Perundingan & Latihan")),
        FeatureGroup("bundle", ServiceType.WEB, Localized("组合配套", "Bundles", "Pakej")),
    )

    val features = listOf(
        CustomFeature("app-pwa", "app", ServiceType.APP, FeatureUnit.from("once"), true, 288800L, Localized("基础 PWA（可安装网页应用）", "Basic PWA (Installable Web App)", "PWA Asas (Aplikasi Web Boleh Dipasang)"), Localized("像 App 一样可添加到手机主屏的网页应用，无需上架应用商店。", "A web app customers can add to their home screen like an app, no app store needed.", "Aplikasi web yang boleh ditambah ke skrin utama seperti aplikasi, tanpa gedung aplikasi.")),
        CustomFeature("app-pwa-pro", "app", ServiceType.APP, FeatureUnit.from("once"), true, 488800L, Localized("商业 PWA", "Business PWA", "PWA Perniagaan"), Localized("带登录、通知和后台管理的商业级 PWA。", "A business-grade PWA with sign-in, notifications and an admin back office.", "PWA bertaraf perniagaan dengan log masuk, notifikasi dan pejabat belakang admin.")),
        CustomFeature("app-webview", "app", ServiceType.APP, FeatureUnit.from("once"), true, 388800L, Localized("WebView 应用", "WebView App", "Aplikasi WebView"), Localized("把现有网站包装成可上架的手机 App。", "Wrap your existing website into an app that can go on the app stores.", "Bungkus laman web sedia ada menjadi aplikasi yang boleh diterbitkan di gedung aplikasi.")),
        CustomFeature("app-android", "app", ServiceType.APP, FeatureUnit.from("once"), true, 588800L, Localized("Android 应用", "Android App", "Aplikasi Android"), Localized("原生 Android App，流畅稳定，可上架 Google Play。", "A native Android app, smooth and stable, ready for Google Play.", "Aplikasi Android asli, lancar dan stabil, sedia untuk Google Play.")),
        CustomFeature("app-ios", "app", ServiceType.APP, FeatureUnit.from("once"), true, 688800L, Localized("iOS 应用", "iOS App", "Aplikasi iOS"), Localized("原生 iPhone App，可上架 App Store。", "A native iPhone app, ready for the App Store.", "Aplikasi iPhone asli, sedia untuk App Store.")),
        CustomFeature("app-customer", "app", ServiceType.APP, FeatureUnit.from("once"), true, 688800L, Localized("客户端应用", "Customer App", "Aplikasi Pelanggan"), Localized("给你的顾客使用的 App，例如下单、预约、会员积分。", "An app for your customers, e.g. ordering, booking or loyalty points.", "Aplikasi untuk pelanggan anda, contohnya pesanan, tempahan atau mata ganjaran.")),
        CustomFeature("appadd-gps", "app-addon", ServiceType.APP, FeatureUnit.from("once"), true, 50000L, Localized("GPS 定位", "GPS Location", "Lokasi GPS"), Localized("获取用户位置，例如附近门店、打卡或地址填写。", "Use the user's location, e.g. nearby outlets, check-ins or address entry.", "Gunakan lokasi pengguna, contohnya cawangan berdekatan, daftar masuk atau alamat.")),
        CustomFeature("appadd-live-location", "app-addon", ServiceType.APP, FeatureUnit.from("once"), true, 88800L, Localized("实时定位", "Live Location Tracking", "Penjejakan Lokasi Langsung"), Localized("在地图上实时显示司机或员工位置。", "Show drivers or staff moving on a map in real time.", "Paparkan pergerakan pemandu atau staf di peta secara langsung.")),
        CustomFeature("appadd-chat", "app-addon", ServiceType.APP, FeatureUnit.from("once"), true, 88800L, Localized("聊天功能", "In-app Chat", "Sembang Dalam Aplikasi"), Localized("App 内一对一聊天，支持文字和图片。", "One-to-one chat inside the app with text and photos.", "Sembang satu-ke-satu dalam aplikasi dengan teks dan foto.")),
        CustomFeature("appadd-payment", "app-addon", ServiceType.APP, FeatureUnit.from("once"), true, 68800L, Localized("在线支付", "Online Payment", "Bayaran Dalam Talian"), Localized("在 App 内直接付款。", "Pay directly inside the app.", "Bayar terus dalam aplikasi.")),
        CustomFeature("appadd-orders", "app-addon", ServiceType.APP, FeatureUnit.from("once"), true, 68800L, Localized("订单管理", "Order Management", "Pengurusan Pesanan"), Localized("在 App 内下单、查看和跟踪订单。", "Place, view and track orders in the app.", "Buat, lihat dan jejak pesanan dalam aplikasi.")),
        CustomFeature("appadd-appstore", "app-addon", ServiceType.APP, FeatureUnit.from("once"), true, 50000L, Localized("App Store 发布协助", "App Store Publishing", "Penerbitan App Store"), Localized("协助准备资料并提交到 App Store 审核上架（开发者账号费用另计）。", "We prepare the listing and submit to App Store review (developer account fee not included).", "Kami sediakan senarai dan hantar untuk semakan App Store (yuran akaun pembangun tidak termasuk).")),
        CustomFeature("des-logo", "design", ServiceType.DESIGN, FeatureUnit.from("once"), true, 25000L, Localized("Logo 设计", "Logo Design", "Reka Bentuk Logo"), Localized("设计品牌标志，提供多款方案和常用格式文件。", "A brand logo with several concepts and files in common formats.", "Logo jenama dengan beberapa konsep dan fail dalam format biasa.")),
        CustomFeature("des-brand", "design", ServiceType.DESIGN, FeatureUnit.from("once"), true, 68800L, Localized("品牌视觉设计", "Brand Visual Design", "Reka Bentuk Visual Jenama"), Localized("Logo 配套的颜色、字体和名片等基础视觉。", "Colours, fonts, business cards and basic visuals to go with your logo.", "Warna, fon, kad perniagaan dan visual asas untuk logo anda.")),
        CustomFeature("des-identity", "design", ServiceType.DESIGN, FeatureUnit.from("once"), true, 128800L, Localized("完整品牌识别设计", "Full Brand Identity", "Identiti Jenama Lengkap"), Localized("完整的品牌手册：Logo、色彩、字体、应用规范和物料设计。", "A complete brand guide: logo, colours, type, usage rules and collateral.", "Panduan jenama lengkap: logo, warna, fon, peraturan penggunaan dan bahan.")),
        CustomFeature("des-web-ui", "design", ServiceType.DESIGN, FeatureUnit.from("page"), true, 15000L, Localized("网站 UI／UX 设计", "Website UI/UX Design", "Reka Bentuk UI/UX Laman Web"), Localized("按页面计费的网站界面和交互设计。", "Website screen and interaction design, priced per page.", "Reka bentuk skrin dan interaksi laman web, harga setiap halaman.")),
        CustomFeature("des-app-ui", "design", ServiceType.DESIGN, FeatureUnit.from("screen"), true, 10000L, Localized("手机应用 UI／UX 设计", "Mobile App UI/UX Design", "Reka Bentuk UI/UX Aplikasi"), Localized("按屏幕计费的 App 界面和交互设计。", "App screen and interaction design, priced per screen.", "Reka bentuk skrin dan interaksi aplikasi, harga setiap skrin.")),
        CustomFeature("mkt-ads", "marketing", ServiceType.DESIGN, FeatureUnit.from("month"), true, 50000L, Localized("Facebook／Instagram 广告管理", "Facebook / Instagram Ads Management", "Pengurusan Iklan Facebook / Instagram"), Localized("策划、投放和优化广告（实际广告费由客户另付）。", "Plan, run and optimise ads (ad spend paid separately by you).", "Rancang, jalankan dan optimumkan iklan (kos iklan dibayar berasingan).")),
        CustomFeature("mkt-social", "marketing", ServiceType.DESIGN, FeatureUnit.from("month"), true, 60000L, Localized("社交媒体管理", "Social Media Management", "Pengurusan Media Sosial"), Localized("每月内容策划、发帖和互动管理。", "Monthly content planning, posting and community management.", "Perancangan kandungan bulanan, siaran dan pengurusan komuniti.")),
        CustomFeature("mkt-video", "marketing", ServiceType.DESIGN, FeatureUnit.from("video"), true, 10000L, Localized("短视频制作", "Short Video Production", "Penghasilan Video Pendek"), Localized("适合 TikTok、Reels 的短视频剪辑制作，按条计费。", "Short videos for TikTok and Reels, priced per video.", "Video pendek untuk TikTok dan Reels, harga setiap video.")),
        CustomFeature("mkt-seo", "marketing", ServiceType.DESIGN, FeatureUnit.from("month"), true, 50000L, Localized("SEO 搜索引擎优化", "SEO", "SEO"), Localized("优化网站，让客户更容易在 Google 上找到你。", "Optimise your site so customers find you more easily on Google.", "Optimumkan laman web supaya pelanggan lebih mudah menemui anda di Google.")),
    )

    val selection = mapOf("app-ios" to 1, "des-app-ui" to 12, "mkt-seo" to 1)

    val requests = listOf(
        CustomRequest("r1", "Loyalty mini app", null, null, ServiceType.APP, "RM 20k–50k", RequestStatus.QUOTING, day(-2)),
        CustomRequest("r2", "Warehouse dashboard", null, null, ServiceType.SYSTEM, "RM 8,088+", RequestStatus.NEW, day(-1),
            items = listOf(RequestItem("app-ios", 1, Localized("iOS 应用", "iOS App", "Aplikasi iOS")), RequestItem("des-app-ui", 12, Localized("手机应用 UI／UX 设计", "Mobile App UI/UX Design", "Reka Bentuk UI/UX Aplikasi")))),
    )

    val orders = listOf(
        Order("o1", "SO-20261222-0001", OrderStatus.PARTIALLY_PAID, "deposit_50", 388_800, 194_400, 194_400, Instant.now().minusSeconds(3_600),
            listOf(OrderItem("web-ecommerce", products[3].names, 1, 388_800))),
        Order("o2", "SO-20261220-0007", OrderStatus.PAID, "full", 188_800, 188_800, 188_800, Instant.now().minusSeconds(86_400 * 2),
            listOf(OrderItem("web-starter", products[0].names, 1, 188_800))),
    )

    val leads = listOf(
        Lead("l1", "Jason Wong", "Wong Trading", LeadTemperature.HOT),
        Lead("l2", "Nurul Izzah", "Izzah Bakery", LeadTemperature.WARM),
        Lead("l3", "Ravi Kumar", "RK Fitness", LeadTemperature.CONVERTED),
    )

    val approvals = listOf(
        Approval("a1", ApprovalKind.AGENT, "Siti Nur"),
        Approval("a2", ApprovalKind.PAYOUT, "#A1B2C3D4"),
    )

    val commissions = listOf(
        Commission("c1", "o1", "web-ecommerce", 15_000, CommissionStatus.PENDING, Instant.now().minusSeconds(3_600), Instant.now().plusSeconds(86_400 * 14)),
        Commission("c2", "o2", "web-starter", 14_500, CommissionStatus.AVAILABLE, Instant.now().minusSeconds(86_400 * 20), Instant.now().minusSeconds(86_400 * 6)),
    )

    fun profile(role: Role) = when (role) {
        Role.CUSTOMER -> UserProfile("Aisha Rahman", "aisha@example.com", "")
        Role.AGENT -> UserProfile("Daniel Lim", "daniel@example.com", "")
        Role.ADMIN -> UserProfile("Stellar Admin", "admin@example.com", "")
    }
}
