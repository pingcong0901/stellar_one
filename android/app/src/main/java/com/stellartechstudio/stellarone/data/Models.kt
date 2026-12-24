package com.stellartechstudio.stellarone.data

import androidx.annotation.StringRes
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.rounded.NoteAdd
import androidx.compose.material.icons.automirrored.rounded.Undo
import androidx.compose.material.icons.rounded.AccountBalanceWallet
import androidx.compose.material.icons.rounded.Apps
import androidx.compose.material.icons.rounded.AutoAwesome
import androidx.compose.material.icons.rounded.Build
import androidx.compose.material.icons.rounded.CreditCard
import androidx.compose.material.icons.rounded.Description
import androidx.compose.material.icons.rounded.Dns
import androidx.compose.material.icons.rounded.Groups
import androidx.compose.material.icons.rounded.Language
import androidx.compose.material.icons.rounded.Palette
import androidx.compose.material.icons.rounded.Person
import androidx.compose.material.icons.rounded.PersonAdd
import androidx.compose.material.icons.rounded.PhoneIphone
import androidx.compose.material.icons.rounded.ShoppingBag
import androidx.compose.material.icons.rounded.WorkspacePremium
import androidx.compose.ui.graphics.vector.ImageVector
import com.stellartechstudio.stellarone.R
import java.time.Instant
import java.time.LocalDate

enum class Role(@StringRes val title: Int, val icon: ImageVector) {
    CUSTOMER(R.string.role_customer, Icons.Rounded.Person),
    AGENT(R.string.role_agent, Icons.Rounded.Groups),
    ADMIN(R.string.role_admin, Icons.Rounded.WorkspacePremium),
    ;

    companion object {
        /** so_profiles.role → Role (unknown values fall back to the least-privileged role). */
        fun from(raw: String?): Role = when (raw) {
            "admin" -> ADMIN
            "agent" -> AGENT
            else -> CUSTOMER
        }
    }
}

/** App language used to pick the zh / en / ms column of three-language rows. */
fun currentLanguage(): String = when (java.util.Locale.getDefault().language) {
    "zh" -> "zh"
    "ms" -> "ms"
    else -> "en"
}

/** A three-language text from the database (name_zh / name_en / name_ms …). */
data class Localized(val zh: String, val en: String, val ms: String) {
    val current: String
        get() = when (currentLanguage()) {
            "zh" -> zh.ifBlank { en }
            "ms" -> ms.ifBlank { en }
            else -> en
        }

    companion object {
        fun same(value: String) = Localized(value, value, value)
    }
}

enum class AppTab { HOME, SHOP, CUSTOM, PROJECTS, ME }

// ---- Shop ----

/** so_product_categories.code */
enum class ProductCategory(val code: String, @StringRes val title: Int, val icon: ImageVector) {
    WEBSITE("website", R.string.shop_cat_website, Icons.Rounded.Language),
    SYSTEM("system", R.string.shop_cat_system, Icons.Rounded.Dns),
    AI("ai", R.string.shop_cat_ai, Icons.Rounded.AutoAwesome),
    SERVICE("service", R.string.shop_cat_service, Icons.Rounded.Build),
    ;

    companion object {
        fun from(code: String?): ProductCategory = entries.firstOrNull { it.code == code } ?: SERVICE
    }
}

/** A row of so_products. Prices are tax-inclusive integer sen (no "from" prices). */
data class Product(
    /** so_products.sku */
    val id: String,
    val names: Localized,
    val category: ProductCategory,
    val priceSen: Long,
    /** 1.0 = full payment; 0.5 = 50% deposit to start (RM3,888 and above). */
    val depositRatio: Double = 1.0,
    val yearly: Boolean = false,
    val summaries: Localized = Localized.same(""),
    val deliveries: Localized = Localized.same(""),
    /** Only readable by agents and admins (so_product_commissions); null otherwise or when not configured. */
    val commissionRate: Double? = null,
    /** null = unlimited (services). */
    val stock: Int? = null,
    val sold: Int = 0,
    val listedAt: LocalDate = LocalDate.now(),
    /** Editorial ranking used for "Recommended" (lower = higher). */
    val rank: Int = 100,
    val active: Boolean = true,
    val coverUrl: String? = null,
) {
    val name: String get() = names.current
    val summary: String get() = summaries.current
    val delivery: String get() = deliveries.current
    val price: Double get() = priceSen / 100.0
    val icon: ImageVector get() = category.icon
    val isDeposit: Boolean get() = depositRatio < 1.0
    /** Amount charged at checkout for one unit (the server recomputes it; this is display only). */
    val dueNowSen: Long get() = Math.round(priceSen * depositRatio)
    /** Estimated commission (tax is 0 today; the server uses the net amount actually received). */
    val commission: Double? get() = commissionRate?.let { price * it }
}

enum class ProductSort(@StringRes val title: Int) {
    FEATURED(R.string.sort_featured),
    BEST_SELLING(R.string.sort_best),
    NEWEST(R.string.sort_newest),
    PRICE_HIGH(R.string.sort_price_desc),
    PRICE_LOW(R.string.sort_price_asc),
    ;

    fun sort(products: List<Product>): List<Product> = when (this) {
        FEATURED -> products.sortedBy { it.rank }
        BEST_SELLING -> products.sortedByDescending { it.sold }
        NEWEST -> products.sortedByDescending { it.listedAt }
        PRICE_HIGH -> products.sortedByDescending { it.price }
        PRICE_LOW -> products.sortedBy { it.price }
    }
}

data class CartLine(val product: Product, val quantity: Int)

/** Budget ranges offered on the request form (also the values the AI advisor returns). */

// ---- Custom requests ----

enum class ServiceType(@StringRes val title: Int, val icon: ImageVector) {
    APP(R.string.custom_type_app, Icons.Rounded.PhoneIphone),
    WEB(R.string.custom_type_web, Icons.Rounded.Language),
    SYSTEM(R.string.custom_type_system, Icons.Rounded.Dns),
    DESIGN(R.string.custom_type_design, Icons.Rounded.Palette),
}

enum class RequestStatus(@StringRes val title: Int) {
    NEW(R.string.status_new),
    QUOTING(R.string.status_quoting),
    APPROVED(R.string.status_approved),
    REJECTED(R.string.status_rejected),
}

enum class Timeline(@StringRes val title: Int) {
    ONE_MONTH(R.string.custom_timeline_1m),
    THREE_MONTHS(R.string.custom_timeline_3m),
    FLEXIBLE(R.string.custom_timeline_flex),
}

data class CustomRequest(
    val id: String,
    val title: String,
    /** Customer name when the viewer may read it (admin); null otherwise. */
    val client: String?,
    val agent: String?,
    val type: ServiceType,
    val budget: String,
    val status: RequestStatus,
    val date: LocalDate,
    /** Feature snapshot priced by the server (so_price_custom_request). */
    val items: List<RequestItem> = emptyList(),
)

// ---- Custom feature price list (so_custom_features) ----

enum class FeatureUnit(val code: String, @StringRes val suffix: Int?) {
    ONCE("once", null),
    PAGE("page", R.string.unit_page),
    SCREEN("screen", R.string.unit_screen),
    VIDEO("video", R.string.unit_video),
    HOUR("hour", R.string.unit_hour),
    MONTH("month", R.string.unit_month),
    YEAR("year", R.string.unit_year);

    /** Priced per piece: the customer chooses a quantity. */
    val countable: Boolean get() = this == PAGE || this == SCREEN || this == VIDEO || this == HOUR

    companion object {
        fun from(code: String) = entries.firstOrNull { it.code == code } ?: ONCE
    }
}

data class FeatureGroup(
    val code: String,
    val serviceType: ServiceType,
    val name: Localized,
)

data class CustomFeature(
    val code: String,
    val groupCode: String,
    val serviceType: ServiceType,
    val unit: FeatureUnit,
    val isFrom: Boolean,
    val priceSen: Long,
    val name: Localized,
    val description: Localized,
)

data class RequestItem(val code: String, val qty: Int, val name: Localized)

/** Reference totals of a selection; the server recomputes the same numbers on submit. */
data class FeatureEstimate(val onceSen: Long = 0, val monthlySen: Long = 0, val yearlySen: Long = 0) {
    companion object {
        fun of(features: List<CustomFeature>, selection: Map<String, Int>): FeatureEstimate {
            var once = 0L
            var monthly = 0L
            var yearly = 0L
            features.forEach { f ->
                val qty = selection[f.code] ?: return@forEach
                when (f.unit) {
                    FeatureUnit.MONTH -> monthly += f.priceSen
                    FeatureUnit.YEAR -> yearly += f.priceSen
                    else -> once += f.priceSen * (if (f.unit.countable) qty else 1)
                }
            }
            return FeatureEstimate(once, monthly, yearly)
        }
    }
}

// ---- Projects ----

enum class ProjectStage(@StringRes val title: Int) {
    DISCOVERY(R.string.projects_ms_discovery),
    DESIGN(R.string.projects_ms_design),
    DEVELOPMENT(R.string.projects_ms_development),
    TESTING(R.string.projects_ms_testing),
    LAUNCH(R.string.projects_ms_launch),
}

enum class ProjectStatus(@StringRes val title: Int) {
    IN_PROGRESS(R.string.status_in_progress),
    REVIEW(R.string.status_review),
    COMPLETED(R.string.status_completed),
}

data class Milestone(
    val id: String,
    val stage: ProjectStage,
    val titles: Localized,
    val status: String,
    val planned: LocalDate?,
    val completed: LocalDate?,
)

data class Project(
    val id: String,
    val name: String,
    /** Names are only present when RLS lets the viewer read that profile. */
    val client: String?,
    val agent: String?,
    val manager: String?,
    val value: Double,
    val stage: ProjectStage,
    val progress: Float,
    val status: ProjectStatus,
    val due: LocalDate?,
    val start: LocalDate?,
    val orderId: String? = null,
    val developer: String = "Stellar Tech Studio",
    val version: String = "—",
    val size: String = "—",
    val milestones: List<Milestone> = emptyList(),
    /** Agent view: commission recorded for this project's order (so_commissions). */
    val commission: Double? = null,
    val commissionPaid: Boolean = false,
)

// ---- Agent & admin ----

/** so_leads.status */
enum class LeadTemperature(val code: String, @StringRes val title: Int) {
    HOT("qualified", R.string.lead_hot),
    WARM("contacted", R.string.lead_warm),
    NEW("new", R.string.status_new),
    CONVERTED("converted", R.string.lead_converted),
    LOST("lost", R.string.lead_lost),
    ;

    companion object {
        fun from(code: String?) = entries.firstOrNull { it.code == code } ?: NEW
    }
}

data class Lead(val id: String, val name: String, val company: String, val temperature: LeadTemperature)

/** so_approvals.kind */
enum class ApprovalKind(val code: String, @StringRes val title: Int, val icon: ImageVector) {
    AGENT("agent_application", R.string.approval_agent, Icons.Rounded.PersonAdd),
    ROLE("role_change", R.string.approval_role, Icons.Rounded.Groups),
    PAYOUT("commission_payout", R.string.approval_payout, Icons.Rounded.AccountBalanceWallet),
    REFUND("refund", R.string.approval_refund, Icons.AutoMirrored.Rounded.Undo),
    QUOTE("quotation", R.string.approval_quote, Icons.Rounded.Description),
    OTHER("other", R.string.approval_other, Icons.Rounded.Apps),
    ;

    companion object {
        fun from(code: String?) = entries.firstOrNull { it.code == code } ?: OTHER
    }
}

data class Approval(val id: String, val kind: ApprovalKind, val subject: String)

enum class ActivityKind(@StringRes val title: Int, val icon: ImageVector) {
    ORDER(R.string.activity_order, Icons.Rounded.ShoppingBag),
    REQUEST(R.string.activity_request, Icons.AutoMirrored.Rounded.NoteAdd),
    AGENT(R.string.activity_agent, Icons.Rounded.PersonAdd),
    PAYMENT(R.string.activity_payment, Icons.Rounded.CreditCard),
}

data class Activity(val id: String, val kind: ActivityKind, val argument: String, val time: Instant)

data class RevenuePoint(val month: LocalDate, val amount: Double)

// ---- Appearance ----

enum class AppearanceMode(@StringRes val title: Int, val nightMode: Int) {
    SYSTEM(R.string.me_appearance_system, androidx.appcompat.app.AppCompatDelegate.MODE_NIGHT_FOLLOW_SYSTEM),
    LIGHT(R.string.me_appearance_light, androidx.appcompat.app.AppCompatDelegate.MODE_NIGHT_NO),
    DARK(R.string.me_appearance_dark, androidx.appcompat.app.AppCompatDelegate.MODE_NIGHT_YES),
}

// ---- Home ad banners ----

sealed interface AdTarget {
    data class ProductPage(val productId: String) : AdTarget
    data class Tab(val tab: AppTab) : AdTarget
    data class Link(val url: String) : AdTarget
}

/** A row of so_banners (active only). */
data class AdBanner(
    val id: String,
    val titles: Localized,
    val imageUrl: String,
    val target: AdTarget?,
) {
    val title: String get() = titles.current
}

// ---- Account ----

enum class MembershipTier(@StringRes val title: Int) {
    GOLD(R.string.member_gold),
    PLATINUM(R.string.member_platinum),
    PARTNER(R.string.member_partner),
}

val Role.membership: MembershipTier
    get() = when (this) {
        Role.CUSTOMER -> MembershipTier.GOLD
        Role.AGENT -> MembershipTier.PARTNER
        Role.ADMIN -> MembershipTier.PLATINUM
    }

data class UserProfile(val name: String, val email: String, val phone: String)

// ---- Orders, invoices, commissions ----

/** so_orders.status */
enum class OrderStatus(val code: String, @StringRes val title: Int) {
    PENDING_PAYMENT("pending_payment", R.string.order_status_pending_payment),
    PAID("paid", R.string.order_status_paid),
    PARTIALLY_PAID("partially_paid", R.string.order_status_partially_paid),
    FAILED("failed", R.string.order_status_failed),
    CANCELLED("cancelled", R.string.order_status_cancelled),
    REFUNDED("refunded", R.string.order_status_refunded),
    ;

    companion object {
        fun from(code: String?) = entries.firstOrNull { it.code == code } ?: PENDING_PAYMENT
    }
}

data class OrderItem(val sku: String, val names: Localized, val quantity: Int, val unitPriceSen: Long)

data class Order(
    val id: String,
    val orderNo: String,
    val status: OrderStatus,
    val paymentStage: String,
    val contractTotalSen: Long,
    val amountDueSen: Long,
    val amountPaidSen: Long,
    val createdAt: Instant,
    val items: List<OrderItem>,
)

data class Invoice(
    val id: String,
    val invoiceNo: String,
    val orderId: String,
    val totalPaidSen: Long,
    val paymentStage: String,
    val status: String,
    val issuerName: String,
    val issuerRegNo: String,
    val issuedAt: Instant,
    val issuerEmail: String = Links.SUPPORT_EMAIL,
    val subtotalExclTaxSen: Long = totalPaidSen,
    val taxRate: Double = 0.0,
    val taxAmountSen: Long = 0,
    val isTaxInclusive: Boolean = true,
)

/** so_commissions.status */
enum class CommissionStatus(val code: String, @StringRes val title: Int) {
    PENDING("pending", R.string.wallet_pending),
    AVAILABLE("available", R.string.wallet_available),
    APPROVED("approved", R.string.wallet_approved),
    PAID("paid", R.string.wallet_paid),
    REVERSED("reversed", R.string.wallet_reversed),
    ;

    companion object {
        fun from(code: String?) = entries.firstOrNull { it.code == code } ?: PENDING
    }
}

data class Commission(
    val id: String,
    val sourceId: String,
    val sku: String?,
    val commissionSen: Long,
    val status: CommissionStatus,
    val earnedAt: Instant,
    val coolingOffUntil: Instant,
)

/** so_agent_commission_balances (one row per agent). */
data class CommissionBalance(
    val pendingSen: Long = 0,
    val availableSen: Long = 0,
    val approvedSen: Long = 0,
    val paidSen: Long = 0,
    val thresholdSen: Long = 10_000,
    val canRequestPayout: Boolean = false,
)

// ---- Notifications ----

/** so_notifications: only i18n keys + params are stored; text is resolved on display. */
data class AppNotification(
    val id: String,
    val icon: ImageVector,
    val titleKey: String,
    val bodyKey: String?,
    /** Positional arguments for the body: order number, formatted amount. */
    val args: List<String>,
    val time: Instant,
    val read: Boolean = false,
)
