package com.stellartechstudio.stellarone.data

import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.rounded.Undo
import androidx.compose.material.icons.rounded.AccountBalanceWallet
import androidx.compose.material.icons.rounded.ErrorOutline
import androidx.compose.material.icons.rounded.ShoppingBag
import com.stellartechstudio.stellarone.data.SupabaseApi.Companion.encode
import org.json.JSONArray
import org.json.JSONObject
import java.time.Instant
import java.time.LocalDate
import java.time.OffsetDateTime

/**
 * Typed access to the Stellar One `so_*` tables. Every query runs with the user's JWT, so
 * row-level security scopes the rows per role (customer: own rows; agent: own + assigned
 * customers; admin: everything). Amounts and order/commission status are never written here:
 * they are server-managed (so_create_order / stripe-webhook).
 */
class Backend(val api: SupabaseApi) {

    // ---- Profile ----

    data class Me(val role: Role, val name: String, val phone: String)

    suspend fun me(userId: String): Me? {
        val row = api.select("so_profiles?select=role,full_name,phone&id=eq.$userId").optJSONObject(0) ?: return null
        return Me(Role.from(row.optString("role")), row.str("full_name"), row.str("phone"))
    }

    suspend fun updateProfile(userId: String, name: String, phone: String) {
        api.update("so_profiles", "id=eq.$userId", JSONObject().put("full_name", name.take(100)).put("phone", phone.take(32)))
    }

    // ---- Catalog ----

    suspend fun products(includeInactive: Boolean): List<Product> {
        val filter = if (includeInactive) "" else "&is_active=eq.true"
        val rows = api.select("so_products?select=*&order=rank.asc$filter")
        return rows.objects().map(::product)
    }

    /** sku → commission rate; RLS only returns rows to agents and admins. */
    suspend fun commissionRates(): Map<String, Double> =
        api.select("so_product_commissions?select=sku,commission_rate").objects()
            .associate { it.getString("sku") to it.getDouble("commission_rate") }

    suspend fun banners(): List<AdBanner> =
        api.select("so_banners?select=*&is_active=eq.true&order=rank.asc").objects().map { row ->
            val value = row.str("target_value")
            AdBanner(
                id = row.getString("id"),
                titles = Localized(row.str("title_zh"), row.str("title_en"), row.str("title_ms")),
                imageUrl = row.getString("image_url"),
                target = when (row.optString("target_type")) {
                    "product" -> value.takeIf { it.isNotBlank() }?.let { AdTarget.ProductPage(it) }
                    "custom" -> AdTarget.Tab(AppTab.CUSTOM)
                    "category" -> AdTarget.Tab(AppTab.SHOP)
                    "url" -> value.takeIf { it.startsWith("https://") }?.let { AdTarget.Link(it) }
                    else -> null
                },
            )
        }

    /** Admin only (RLS). */
    suspend fun saveProduct(product: Product, isNew: Boolean) {
        val body = JSONObject()
            .put("category", product.category.code)
            .put("name_zh", product.names.zh)
            .put("name_en", product.names.en)
            .put("name_ms", product.names.ms)
            .put("price_sen", product.priceSen)
            .put("deposit_ratio", product.depositRatio)
            .put("stock", product.stock ?: JSONObject.NULL)
            .put("is_active", product.active)
        if (isNew) {
            api.insert("so_products", body.put("sku", product.id).put("rank", product.rank))
        } else {
            api.update("so_products", "sku=eq.${encode(product.id)}", body)
        }
        product.commissionRate?.let { rate ->
            api.insert("so_product_commissions", JSONObject().put("sku", product.id).put("commission_rate", rate), upsert = true)
        }
    }

    // ---- Cart & favourites (own rows only) ----

    suspend fun cart(): Map<String, Int> =
        api.select("so_cart_items?select=sku,quantity").objects().associate { it.getString("sku") to it.getInt("quantity") }

    suspend fun setCartQuantity(userId: String, sku: String, quantity: Int) {
        if (quantity > 0) {
            api.insert(
                "so_cart_items?on_conflict=user_id,sku",
                JSONObject().put("user_id", userId).put("sku", sku).put("quantity", quantity.coerceAtMost(99)),
                upsert = true,
            )
        } else {
            api.delete("so_cart_items", "sku=eq.${encode(sku)}")
        }
    }

    suspend fun clearCart(userId: String) = api.delete("so_cart_items", "user_id=eq.$userId")

    suspend fun favorites(): List<String> =
        api.select("so_favorites?select=sku").objects().map { it.getString("sku") }

    suspend fun setFavorite(userId: String, sku: String, favorite: Boolean) {
        if (favorite) {
            api.insert("so_favorites?on_conflict=user_id,sku", JSONObject().put("user_id", userId).put("sku", sku), upsert = true)
        } else {
            api.delete("so_favorites", "sku=eq.${encode(sku)}")
        }
    }

    // ---- Orders & invoices ----

    suspend fun orders(): List<Order> =
        api.select(
            "so_orders?select=id,order_no,status,payment_stage,contract_total_sen,amount_due_sen,amount_paid_sen,created_at," +
                "so_order_items(sku,name_snapshot,quantity,unit_price_sen)&order=created_at.desc&limit=100",
        ).objects().map { row ->
            Order(
                id = row.getString("id"),
                orderNo = row.getString("order_no"),
                status = OrderStatus.from(row.optString("status")),
                paymentStage = row.optString("payment_stage"),
                contractTotalSen = row.optLong("contract_total_sen"),
                amountDueSen = row.optLong("amount_due_sen"),
                amountPaidSen = row.optLong("amount_paid_sen"),
                createdAt = row.instant("created_at") ?: Instant.now(),
                items = row.optJSONArray("so_order_items").objects().map { item ->
                    val names = item.optJSONObject("name_snapshot") ?: JSONObject()
                    OrderItem(
                        sku = item.getString("sku"),
                        names = Localized(names.str("zh"), names.str("en"), names.str("ms")),
                        quantity = item.optInt("quantity"),
                        unitPriceSen = item.optLong("unit_price_sen"),
                    )
                },
            )
        }

    suspend fun invoices(): List<Invoice> =
        api.select("so_invoices?select=*&order=issued_at.desc&limit=100").objects().map { row ->
            Invoice(
                id = row.getString("id"),
                invoiceNo = row.getString("invoice_no"),
                orderId = row.getString("order_id"),
                totalPaidSen = row.optLong("total_paid_sen"),
                paymentStage = row.optString("payment_stage"),
                status = row.optString("status"),
                issuerName = row.str("issuer_name"),
                issuerRegNo = row.str("issuer_reg_no"),
                issuedAt = row.instant("issued_at") ?: Instant.now(),
                issuerEmail = row.str("issuer_email").ifBlank { Links.SUPPORT_EMAIL },
                subtotalExclTaxSen = row.optLong("subtotal_excl_tax_sen", row.optLong("total_paid_sen")),
                taxRate = row.optDouble("tax_rate", 0.0).let { if (it.isNaN()) 0.0 else it },
                taxAmountSen = Math.round(row.optDouble("tax_amount_myr", 0.0).let { if (it.isNaN()) 0.0 else it } * 100),
                isTaxInclusive = row.optBoolean("is_tax_inclusive", true),
            )
        }

    // ---- Custom requests ----

    suspend fun featureGroups(): List<FeatureGroup> =
        api.select("so_custom_feature_groups?select=code,service_type,name_zh,name_en,name_ms&is_active=eq.true&order=rank.asc")
            .objects().map { row ->
                FeatureGroup(
                    code = row.getString("code"),
                    serviceType = serviceType(row.optString("service_type")),
                    name = Localized(row.str("name_zh"), row.str("name_en"), row.str("name_ms")),
                )
            }

    suspend fun features(): List<CustomFeature> =
        api.select("so_custom_features?select=*&is_active=eq.true&order=group_code.asc,rank.asc")
            .objects().map { row ->
                CustomFeature(
                    code = row.getString("code"),
                    groupCode = row.getString("group_code"),
                    serviceType = serviceType(row.optString("service_type")),
                    unit = FeatureUnit.from(row.optString("unit")),
                    isFrom = row.optBoolean("is_from", true),
                    priceSen = row.optLong("price_sen"),
                    name = Localized(row.str("name_zh"), row.str("name_en"), row.str("name_ms")),
                    description = Localized(row.str("desc_zh"), row.str("desc_en"), row.str("desc_ms")),
                )
            }

    suspend fun requests(): List<CustomRequest> =
        api.select("so_custom_requests?select=id,title,service_type,budget_range,budget_min_sen,budget_max_sen,status,created_at,items&order=created_at.desc&limit=200")
            .objects().map { row ->
                CustomRequest(
                    id = row.getString("id"),
                    title = row.getString("title"),
                    client = null,
                    agent = null,
                    type = serviceType(row.optString("service_type")),
                    budget = budgetText(row.optLongOrNull("budget_min_sen"), row.optLongOrNull("budget_max_sen")) ?: row.str("budget_range"),
                    status = RequestStatus.entries.firstOrNull { it.name.equals(row.optString("status"), true) } ?: RequestStatus.NEW,
                    date = row.instant("created_at")?.let { it.atZone(java.time.ZoneId.systemDefault()).toLocalDate() } ?: LocalDate.now(),
                    items = (row.optJSONArray("items") ?: JSONArray()).objects().map {
                        RequestItem(it.str("code"), it.optInt("qty", 1), Localized(it.str("name_zh"), it.str("name_en"), it.str("name_ms")))
                    },
                )
            }

    private fun serviceType(code: String) =
        ServiceType.entries.firstOrNull { it.name.equals(code, true) } ?: ServiceType.APP

    /**
     * Customers submit for themselves (agent_id left empty: the so_custom_requests_fill_agent trigger attaches
     * their assigned agent); agents submit for a customer assigned to them. The insert policy enforces both.
     * Only feature codes and quantities are sent: the so_custom_requests_price trigger rebuilds the snapshot,
     * service type and reference prices from so_custom_features.
     */
    /** "RM 5,000 – RM 15,000"; one-sided ranges show "≥" / "≤". */
    private fun budgetText(min: Long?, max: Long?): String? {
        fun fmt(sen: Long) = com.stellartechstudio.stellarone.ui.components.Format.money(sen / 100.0)
        return when {
            min != null && max != null -> "${fmt(min)} – ${fmt(max)}"
            min != null -> "≥ ${fmt(min)}"
            max != null -> "≤ ${fmt(max)}"
            else -> null
        }
    }

    private fun JSONObject.optLongOrNull(key: String): Long? = if (isNull(key) || !has(key)) null else optLong(key)

    suspend fun submitRequest(
        userId: String,
        role: Role,
        customerId: String?,
        title: String,
        type: ServiceType,
        items: Map<String, Int>,
        timeline: Timeline?,
        details: String,
        budgetMin: Long? = null,
        budgetMax: Long? = null,
    ) {
        val list = JSONArray()
        items.forEach { (code, qty) -> list.put(JSONObject().put("code", code).put("qty", qty)) }
        val body = JSONObject()
            .put("submitted_by", userId)
            .put("customer_id", if (role == Role.AGENT) customerId else userId)
            .put("agent_id", if (role == Role.AGENT) userId else JSONObject.NULL)
            .put("title", title.take(200))
            .put("service_type", type.name.lowercase())
            .put("description", details.take(8000))
            .put("source", "form")
            .put("items", list)
        timeline?.let { body.put("timeline", timelineCode(it)) }
        budgetMin?.let { body.put("budget_min_sen", it * 100) }
        budgetMax?.let { body.put("budget_max_sen", it * 100) }
        api.insert("so_custom_requests", body)
    }

    /** Admin only (RLS). */
    suspend fun setRequestStatus(id: String, status: RequestStatus) {
        api.update("so_custom_requests", "id=eq.$id", JSONObject().put("status", status.name.lowercase()))
    }


    // ---- Projects ----

    suspend fun projects(): List<Project> =
        api.select(
            "so_projects?select=*,so_project_milestones(id,stage,title_zh,title_en,title_ms,status,planned_date,completed_date,rank)" +
                "&order=created_at.desc&limit=200",
        ).objects().map { row ->
            Project(
                id = row.getString("id"),
                name = row.getString("name"),
                client = null,
                agent = null,
                manager = null,
                value = row.optLong("contract_total_sen") / 100.0,
                stage = stage(row.optString("stage")),
                progress = row.optDouble("progress", 0.0).toFloat(),
                status = when (row.optString("status")) {
                    "review" -> ProjectStatus.REVIEW
                    "completed" -> ProjectStatus.COMPLETED
                    else -> ProjectStatus.IN_PROGRESS
                },
                due = row.date("due_date"),
                start = row.date("start_date"),
                orderId = row.str("order_id").ifBlank { null },
                version = row.str("version").ifBlank { "—" },
                milestones = row.optJSONArray("so_project_milestones").objects()
                    .sortedBy { it.optInt("rank") }
                    .map { m ->
                        Milestone(
                            id = m.getString("id"),
                            stage = stage(m.optString("stage")),
                            titles = Localized(m.str("title_zh"), m.str("title_en"), m.str("title_ms")),
                            status = m.optString("status"),
                            planned = m.date("planned_date"),
                            completed = m.date("completed_date"),
                        )
                    },
            )
        }

    // ---- Agent ----

    suspend fun commissions(): List<Commission> =
        api.select("so_commissions?select=id,source_id,sku,commission_sen,status,earned_at,cooling_off_until&order=earned_at.desc&limit=200")
            .objects().map { row ->
                Commission(
                    id = row.getString("id"),
                    sourceId = row.getString("source_id"),
                    sku = row.str("sku").ifBlank { null },
                    commissionSen = row.optLong("commission_sen"),
                    status = CommissionStatus.from(row.optString("status")),
                    earnedAt = row.instant("earned_at") ?: Instant.now(),
                    coolingOffUntil = row.instant("cooling_off_until") ?: Instant.now(),
                )
            }

    suspend fun commissionBalance(userId: String): CommissionBalance {
        val row = api.select("so_agent_commission_balances?select=*&agent_id=eq.$userId").optJSONObject(0) ?: return CommissionBalance()
        return CommissionBalance(
            pendingSen = row.optLong("pending_sen"),
            availableSen = row.optLong("available_sen"),
            approvedSen = row.optLong("approved_sen"),
            paidSen = row.optLong("paid_sen"),
            thresholdSen = row.optLong("payout_threshold_sen", 10_000),
            canRequestPayout = row.optBoolean("can_request_payout"),
        )
    }

    suspend fun referralCode(userId: String): String? =
        api.select("so_agent_profiles?select=referral_code&agent_id=eq.$userId").optJSONObject(0)?.str("referral_code")?.ifBlank { null }

    suspend fun agentCustomerIds(userId: String): List<String> =
        api.select("so_agent_customers?select=customer_id&agent_id=eq.$userId").objects().map { it.getString("customer_id") }

    /** Names of assigned customers (RLS: so_profiles_select_agent_customers). */
    suspend fun profileNames(ids: List<String>): Map<String, String> {
        if (ids.isEmpty()) return emptyMap()
        return api.select("so_profiles?select=id,full_name&id=in.(${ids.joinToString(",")})").objects()
            .associate { it.getString("id") to it.str("full_name") }
            .filterValues { it.isNotBlank() }
    }

    suspend fun leads(): List<Lead> =
        api.select("so_leads?select=id,company,contact_name,status&order=created_at.desc&limit=100").objects().map { row ->
            Lead(row.getString("id"), row.str("contact_name"), row.str("company"), LeadTemperature.from(row.optString("status")))
        }

    // ---- Admin ----

    suspend fun approvals(): List<Approval> =
        api.select("so_approvals?select=id,kind,payload,note&status=eq.pending&order=created_at.desc&limit=50").objects().map { row ->
            val payload = row.optJSONObject("payload")
            val subject = payload?.str("subject")?.ifBlank { null } ?: row.str("note").ifBlank { null } ?: row.getString("id").take(8)
            Approval(row.getString("id"), ApprovalKind.from(row.optString("kind")), subject)
        }

    /** Records the decision only; follow-up actions (role change, payout, refund) stay with finance / admin tools. */
    suspend fun decideApproval(id: String, userId: String, approve: Boolean) {
        api.update(
            "so_approvals",
            "id=eq.$id&status=eq.pending",
            JSONObject()
                .put("status", if (approve) "approved" else "rejected")
                .put("decided_by", userId)
                .put("decided_at", OffsetDateTime.now().toString()),
        )
    }

    suspend fun agentCount(): Int = api.select("so_agent_profiles?select=agent_id&status=eq.active").length()

    // ---- Notifications ----

    suspend fun notifications(): List<AppNotification> =
        api.select("so_notifications?select=*&order=created_at.desc&limit=50").objects().map { row ->
            val params = row.optJSONObject("params") ?: JSONObject()
            val amount = params.optLong("amount_sen", -1).takeIf { it >= 0 }
            AppNotification(
                id = row.getString("id"),
                icon = notificationIcon(row.optString("type")),
                titleKey = row.getString("title_key"),
                bodyKey = row.str("body_key").ifBlank { null },
                args = listOf(params.str("order_no"), amount?.let { com.stellartechstudio.stellarone.ui.components.Format.sen(it) }.orEmpty()),
                time = row.instant("created_at") ?: Instant.now(),
                read = row.optBoolean("is_read"),
            )
        }

    suspend fun markRead(ids: List<String>) {
        if (ids.isEmpty()) return
        api.update(
            "so_notifications",
            "id=in.(${ids.joinToString(",")})",
            JSONObject().put("is_read", true).put("read_at", OffsetDateTime.now().toString()),
        )
    }

    // ---- Account ----

    sealed class DeleteResult {
        data object Deleted : DeleteResult()
        data object AgentHasUnsettledCommissions : DeleteResult()
        data object Failed : DeleteResult()
    }

    suspend fun deleteAccount(): DeleteResult {
        val (status, body) = api.invoke("delete-account", JSONObject().put("confirm", "DELETE"))
        return when {
            status in 200..299 -> DeleteResult.Deleted
            body?.optString("error") == "agent_has_unsettled_commissions" -> DeleteResult.AgentHasUnsettledCommissions
            else -> DeleteResult.Failed
        }
    }

    // ---- Parsing helpers ----

    private fun product(row: JSONObject) = Product(
        id = row.getString("sku"),
        names = Localized(row.str("name_zh"), row.str("name_en"), row.str("name_ms")),
        category = ProductCategory.from(row.optString("category")),
        priceSen = row.getLong("price_sen"),
        depositRatio = row.optDouble("deposit_ratio", 1.0),
        yearly = row.optString("billing_type") == "yearly",
        summaries = Localized(row.str("summary_zh"), row.str("summary_en"), row.str("summary_ms")),
        deliveries = Localized(row.str("delivery_zh"), row.str("delivery_en"), row.str("delivery_ms")),
        stock = if (row.isNull("stock")) null else row.optInt("stock"),
        sold = row.optInt("sold_count"),
        listedAt = row.instant("published_at")?.let { it.atZone(java.time.ZoneId.systemDefault()).toLocalDate() } ?: LocalDate.now(),
        rank = row.optInt("rank", 100),
        active = row.optBoolean("is_active", true),
        coverUrl = row.str("cover_url").ifBlank { null },
    )

    private fun stage(code: String) = when (code) {
        "design" -> ProjectStage.DESIGN
        "development" -> ProjectStage.DEVELOPMENT
        "testing" -> ProjectStage.TESTING
        "launch" -> ProjectStage.LAUNCH
        else -> ProjectStage.DISCOVERY
    }

    private fun notificationIcon(type: String) = when {
        type.startsWith("commission") -> Icons.Rounded.AccountBalanceWallet
        type.contains("fail") -> Icons.Rounded.ErrorOutline
        type.contains("refund") -> Icons.AutoMirrored.Rounded.Undo
        else -> Icons.Rounded.ShoppingBag
    }

    companion object {
        fun timelineCode(t: Timeline) = when (t) {
            Timeline.ONE_MONTH -> "1m"
            Timeline.THREE_MONTHS -> "3m"
            Timeline.FLEXIBLE -> "flex"
        }
    }
}

private fun JSONArray?.objects(): List<JSONObject> =
    if (this == null) emptyList() else (0 until length()).mapNotNull { optJSONObject(it) }

/** Null-safe string (JSONObject.optString returns "null" for JSON null). */
private fun JSONObject.str(key: String): String = if (isNull(key)) "" else optString(key)

private fun JSONObject.instant(key: String): Instant? =
    str(key).takeIf { it.isNotBlank() }?.let { runCatching { OffsetDateTime.parse(it).toInstant() }.getOrNull() }

private fun JSONObject.date(key: String): LocalDate? =
    str(key).takeIf { it.isNotBlank() }?.let { runCatching { LocalDate.parse(it.take(10)) }.getOrNull() }
