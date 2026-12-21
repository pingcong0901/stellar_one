package com.stellartechstudio.stellarone

import com.stellartechstudio.stellarone.data.Approval
import com.stellartechstudio.stellarone.data.ApprovalKind
import com.stellartechstudio.stellarone.data.Commission
import com.stellartechstudio.stellarone.data.CommissionBalance
import com.stellartechstudio.stellarone.data.CommissionStatus
import com.stellartechstudio.stellarone.data.CustomRequest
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

    val requests = listOf(
        CustomRequest("r1", "Loyalty mini app", null, null, ServiceType.APP, "RM 20k–50k", RequestStatus.QUOTING, day(-2)),
        CustomRequest("r2", "Warehouse dashboard", null, null, ServiceType.SYSTEM, "RM 50k+", RequestStatus.NEW, day(-1)),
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
