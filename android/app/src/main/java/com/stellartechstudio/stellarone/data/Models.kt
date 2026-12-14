package com.stellartechstudio.stellarone.data

import androidx.annotation.StringRes
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.rounded.NoteAdd
import androidx.compose.material.icons.automirrored.rounded.Undo
import androidx.compose.material.icons.rounded.Apps
import androidx.compose.material.icons.rounded.Build
import androidx.compose.material.icons.rounded.CreditCard
import androidx.compose.material.icons.rounded.Description
import androidx.compose.material.icons.rounded.DesktopWindows
import androidx.compose.material.icons.rounded.Dns
import androidx.compose.material.icons.rounded.Groups
import androidx.compose.material.icons.rounded.Language
import androidx.compose.material.icons.rounded.Palette
import androidx.compose.material.icons.rounded.Person
import androidx.compose.material.icons.rounded.PersonAdd
import androidx.compose.material.icons.rounded.PhoneIphone
import androidx.compose.material.icons.rounded.ShoppingBag
import androidx.compose.material.icons.rounded.SpaceDashboard
import androidx.compose.material.icons.rounded.WorkspacePremium
import androidx.compose.ui.graphics.vector.ImageVector
import com.stellartechstudio.stellarone.R
import java.time.Instant
import java.time.LocalDate

enum class Role(@StringRes val title: Int, val icon: ImageVector, val demoName: String, val demoEmail: String) {
    CUSTOMER(R.string.role_customer, Icons.Rounded.Person, "Aisha Rahman", "aisha@example.com"),
    AGENT(R.string.role_agent, Icons.Rounded.Groups, "Daniel Lim", "daniel@example.com"),
    ADMIN(R.string.role_admin, Icons.Rounded.WorkspacePremium, "Stellar Admin", "admin@example.com"),
}

enum class AppTab { HOME, SHOP, CUSTOM, PROJECTS, ME }

// ---- Shop ----

enum class ProductCategory(@StringRes val title: Int, val icon: ImageVector) {
    SOFTWARE(R.string.shop_cat_software, Icons.Rounded.Apps),
    HARDWARE(R.string.shop_cat_hardware, Icons.Rounded.DesktopWindows),
    SERVICE(R.string.shop_cat_service, Icons.Rounded.Build),
    TEMPLATE(R.string.shop_cat_template, Icons.Rounded.SpaceDashboard),
}

data class Product(
    val id: String,
    val name: String,
    val category: ProductCategory,
    val price: Double,
    val commissionRate: Double,
    val stock: Int,
    val icon: ImageVector,
    @StringRes val description: Int,
    val sold: Int = 0,
    val listedAt: LocalDate = LocalDate.now(),
    /** Editorial ranking used for "Recommended" (lower = higher). */
    val rank: Int = 100,
) {
    val commission: Double get() = price * commissionRate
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
    val client: String,
    val agent: String?,
    val type: ServiceType,
    val budget: String,
    val status: RequestStatus,
    val date: LocalDate,
)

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

data class Project(
    val id: String,
    val name: String,
    val client: String,
    val agent: String?,
    val manager: String,
    val value: Double,
    val commissionRate: Double,
    val stage: ProjectStage,
    val progress: Float,
    val status: ProjectStatus,
    val due: LocalDate,
    val commissionPaid: Boolean,
    val start: LocalDate = LocalDate.now(),
    val developer: String = "Stellar Tech Studio",
    val version: String = "0.1.0",
    val size: String = "—",
) {
    val commission: Double get() = value * commissionRate
}

// ---- Agent & admin ----

enum class LeadTemperature(@StringRes val title: Int) {
    HOT(R.string.lead_hot),
    WARM(R.string.lead_warm),
    NEW(R.string.status_new),
}

data class Lead(val id: String, val name: String, val company: String, val temperature: LeadTemperature, val value: Double)

enum class ApprovalKind(@StringRes val title: Int, val icon: ImageVector) {
    AGENT(R.string.approval_agent, Icons.Rounded.PersonAdd),
    REFUND(R.string.approval_refund, Icons.AutoMirrored.Rounded.Undo),
    QUOTE(R.string.approval_quote, Icons.Rounded.Description),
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
}

data class AdBanner(
    val id: String,
    @StringRes val title: Int,
    @StringRes val badge: Int,
    val icon: ImageVector,
    /** Gradient stops (ARGB). Replaced by [imageUrl] once ads come from the backend. */
    val colors: List<Long>,
    val target: AdTarget,
    val imageUrl: String? = null,
)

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

// ---- Notifications ----

/** [args] may contain string resource ids (Int), resolved when displayed. */
data class AppNotification(
    val id: String,
    val icon: ImageVector,
    @StringRes val text: Int,
    val args: List<Any>,
    val time: Instant,
    val read: Boolean = false,
)
