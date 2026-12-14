package com.stellartechstudio.stellarone.data

import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.ContactPage
import androidx.compose.material.icons.rounded.Description
import androidx.compose.material.icons.rounded.Layers
import androidx.compose.material.icons.rounded.LocalShipping
import androidx.compose.material.icons.rounded.Payments
import androidx.compose.material.icons.rounded.PersonAdd
import androidx.compose.material.icons.rounded.PhoneIphone
import androidx.compose.material.icons.rounded.PointOfSale
import androidx.compose.material.icons.rounded.Print
import androidx.compose.material.icons.rounded.Support
import androidx.compose.material.icons.rounded.Tv
import androidx.compose.material.icons.rounded.Web
import com.stellartechstudio.stellarone.R
import java.time.Instant
import java.time.LocalDate

/** Demo content used until the Stellar One backend is connected. */
object MockData {
    private fun day(offset: Long): LocalDate = LocalDate.now().plusDays(offset)
    private fun minutesAgo(m: Long): Instant = Instant.now().minusSeconds(m * 60)

    val ads = listOf(
        AdBanner("ad-pos", R.string.ad_pos_title, R.string.ad_pos_badge, Icons.Rounded.PointOfSale,
            listOf(0xFF020B1F, 0xFF0A2A6B, 0xFF1547A8), AdTarget.ProductPage("pos")),
        AdBanner("ad-custom", R.string.ad_custom_title, R.string.ad_custom_badge, Icons.Rounded.PhoneIphone,
            listOf(0xFF05060F, 0xFF1B1446, 0xFF3A2A8C), AdTarget.Tab(AppTab.CUSTOM)),
        AdBanner("ad-care", R.string.ad_care_title, R.string.ad_care_badge, Icons.Rounded.Support,
            listOf(0xFF02120F, 0xFF063B3A, 0xFF0E6B5E), AdTarget.ProductPage("care")),
    )

    val products = listOf(
        Product("pos", "Stellar POS", ProductCategory.SOFTWARE, 2999.0, 0.15, 999, Icons.Rounded.PointOfSale, R.string.product_pos_desc, sold = 1280, listedAt = day(-120), rank = 1),
        Product("crm", "Stellar CRM", ProductCategory.SOFTWARE, 1899.0, 0.15, 999, Icons.Rounded.ContactPage, R.string.product_crm_desc, sold = 640, listedAt = day(-60), rank = 3),
        Product("kiosk", "Smart Kiosk K1", ProductCategory.HARDWARE, 4599.0, 0.08, 24, Icons.Rounded.Tv, R.string.product_kiosk_desc, sold = 210, listedAt = day(-14), rank = 2),
        Product("printer", "Receipt Printer P80", ProductCategory.HARDWARE, 459.0, 0.08, 120, Icons.Rounded.Print, R.string.product_printer_desc, sold = 1890, listedAt = day(-200), rank = 5),
        Product("template", "Aurora Web Template", ProductCategory.TEMPLATE, 1299.0, 0.2, 999, Icons.Rounded.Web, R.string.product_template_desc, sold = 430, listedAt = day(-5), rank = 4),
        Product("care", "Stellar Care Plan", ProductCategory.SERVICE, 2400.0, 0.1, 999, Icons.Rounded.Support, R.string.product_care_desc, sold = 760, listedAt = day(-30), rank = 6),
    )

    val projects = listOf(
        Project("p1", "Kopi Lane Ordering App", "Aisha Rahman", "Daniel Lim", "Mei Tan", 38000.0, 0.1, ProjectStage.DEVELOPMENT, 0.62f, ProjectStatus.IN_PROGRESS, day(62), false, start = day(-48), version = "0.8.3", size = "46.2 MB"),
        Project("p2", "Nova Clinic Website", "Aisha Rahman", null, "Arif Hakim", 12500.0, 0.0, ProjectStage.TESTING, 0.9f, ProjectStatus.REVIEW, day(9), false, start = day(-75), version = "1.0.0-rc2", size = "—"),
        Project("p3", "Harbor Logistics ERP", "Harbor Logistics", "Daniel Lim", "Mei Tan", 86000.0, 0.08, ProjectStage.DESIGN, 0.28f, ProjectStatus.IN_PROGRESS, day(140), false, start = day(-20), version = "0.2.0", size = "—"),
        Project("p4", "Lumi Beauty Store", "Lumi Beauty", "Daniel Lim", "Arif Hakim", 18800.0, 0.1, ProjectStage.LAUNCH, 1f, ProjectStatus.COMPLETED, day(-20), true, start = day(-140), version = "1.0.0", size = "38.9 MB"),
        Project("p5", "Greenfield School Portal", "Greenfield School", "Siti Nur", "Mei Tan", 24000.0, 0.1, ProjectStage.DISCOVERY, 0.1f, ProjectStatus.IN_PROGRESS, day(95), false, start = day(-6), version = "0.1.0", size = "—"),
    )

    val requests = listOf(
        CustomRequest("r1", "Loyalty mini app", "Aisha Rahman", null, ServiceType.APP, "RM 20k–50k", RequestStatus.QUOTING, day(-2)),
        CustomRequest("r2", "Warehouse dashboard", "Harbor Logistics", "Daniel Lim", ServiceType.SYSTEM, "RM 50k+", RequestStatus.NEW, day(-1)),
        CustomRequest("r3", "Brand refresh & UI kit", "Lumi Beauty", "Daniel Lim", ServiceType.DESIGN, "RM 5k–20k", RequestStatus.APPROVED, day(-9)),
        CustomRequest("r4", "Company profile site", "Vista Properties", "Siti Nur", ServiceType.WEB, "< RM 5k", RequestStatus.REJECTED, day(-15)),
    )

    val leads = listOf(
        Lead("l1", "Jason Wong", "Wong Trading", LeadTemperature.HOT, 42000.0),
        Lead("l2", "Nurul Izzah", "Izzah Bakery", LeadTemperature.WARM, 8500.0),
        Lead("l3", "Ravi Kumar", "RK Fitness", LeadTemperature.NEW, 15000.0),
    )

    val approvals = listOf(
        Approval("a1", ApprovalKind.AGENT, "Siti Nur"),
        Approval("a2", ApprovalKind.QUOTE, "Harbor Logistics · RM 86,000"),
        Approval("a3", ApprovalKind.REFUND, "#1019 · RM 459"),
    )

    val activities = listOf(
        Activity("e1", ActivityKind.ORDER, "#1024", minutesAgo(12)),
        Activity("e2", ActivityKind.REQUEST, "Harbor Logistics", minutesAgo(180)),
        Activity("e3", ActivityKind.PAYMENT, "RM 12,500", minutesAgo(1200)),
        Activity("e4", ActivityKind.AGENT, "Siti Nur", minutesAgo(1800)),
    )

    fun notifications(role: Role): List<AppNotification> = when (role) {
        Role.CUSTOMER -> listOf(
            AppNotification("n1", Icons.Rounded.Layers, R.string.notif_project_stage, listOf("Kopi Lane Ordering App", R.string.projects_ms_development), minutesAgo(25)),
            AppNotification("n2", Icons.Rounded.Description, R.string.notif_quote_ready, listOf("Loyalty mini app"), minutesAgo(180)),
            AppNotification("n3", Icons.Rounded.LocalShipping, R.string.notif_order_shipped, listOf("#1021"), minutesAgo(60 * 26), read = true),
        )
        Role.AGENT -> listOf(
            AppNotification("n1", Icons.Rounded.Payments, R.string.notif_commission_paid, listOf("RM 1,880"), minutesAgo(40)),
            AppNotification("n2", Icons.Rounded.PersonAdd, R.string.notif_new_lead, listOf("Jason Wong"), minutesAgo(240)),
            AppNotification("n3", Icons.Rounded.Layers, R.string.notif_project_stage, listOf("Harbor Logistics ERP", R.string.projects_ms_design), minutesAgo(60 * 30), read = true),
        )
        Role.ADMIN -> activities.map {
            AppNotification(it.id, it.kind.icon, it.kind.title, listOf(it.argument), it.time, read = it.id == "e4")
        }
    }

    val revenue: List<RevenuePoint> = listOf(98, 122, 115, 148, 162, 186).mapIndexed { i, v ->
        RevenuePoint(LocalDate.now().minusMonths((5 - i).toLong()), v * 1000.0)
    }

    val budgets = listOf("< RM 5k", "RM 5k–20k", "RM 20k–50k", "RM 50k+")

    const val CATALOG_URL = "https://example.com/stellar-one/catalog" // TODO: production domain
    const val REFERRAL_BASE = "https://example.com/stellar-one/join?ref="
}
