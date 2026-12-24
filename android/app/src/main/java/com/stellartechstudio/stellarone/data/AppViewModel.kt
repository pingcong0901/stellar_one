package com.stellartechstudio.stellarone.data

import android.app.Application
import android.content.Context
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.net.Uri
import androidx.compose.runtime.derivedStateOf
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateListOf
import androidx.compose.runtime.mutableStateMapOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import androidx.compose.ui.graphics.ImageBitmap
import androidx.compose.ui.graphics.asImageBitmap
import androidx.lifecycle.AndroidViewModel
import androidx.lifecycle.viewModelScope
import kotlinx.coroutines.async
import kotlinx.coroutines.awaitAll
import kotlinx.coroutines.launch
import org.json.JSONObject
import java.io.File
import java.time.YearMonth
import java.time.ZoneId

/**
 * App state backed by Supabase (Auth + so_* tables). Signed out = [role] is null.
 * The role comes from so_profiles.role (server-controlled), never from the client.
 */
class AppViewModel(application: Application) : AndroidViewModel(application) {
    private val prefs = application.getSharedPreferences("stellar", Context.MODE_PRIVATE)
    val api = SupabaseApi(KeystoreSessionStore(application.getSharedPreferences("stellar.auth", Context.MODE_PRIVATE)))
    private val backend = Backend(api)

    /** null = signed out. */
    var role by mutableStateOf<Role?>(null)
        private set
    /** True while restoring a saved session at launch. */
    var restoring by mutableStateOf(api.session != null)
        private set
    var loading by mutableStateOf(false)
        private set
    /** Set when the last refresh failed (shown as a retry banner). */
    var loadFailed by mutableStateOf(false)
        private set
    var selectedTab by mutableStateOf(AppTab.HOME)
    var notificationsEnabled by mutableStateOf(prefs.getBoolean(KEY_NOTIFICATIONS, true))
        private set

    var appearance by mutableStateOf(Appearance.load(application))
        private set

    fun changeAppearance(mode: AppearanceMode) {
        appearance = mode
        Appearance.save(getApplication(), mode)
    }

    fun setNotifications(enabled: Boolean) {
        notificationsEnabled = enabled
        prefs.edit().putBoolean(KEY_NOTIFICATIONS, enabled).apply()
    }

    val products = mutableStateListOf<Product>()
    val banners = mutableStateListOf<AdBanner>()
    val projects = mutableStateListOf<Project>()
    val requests = mutableStateListOf<CustomRequest>()
    val approvals = mutableStateListOf<Approval>()
    val orders = mutableStateListOf<Order>()
    val invoices = mutableStateListOf<Invoice>()
    val commissions = mutableStateListOf<Commission>()
    val leads = mutableStateListOf<Lead>()
    val favorites = mutableStateListOf<String>()
    private val cart = mutableStateMapOf<String, Int>()
    var commissionBalance by mutableStateOf(CommissionBalance())
        private set
    var referralCode by mutableStateOf<String?>(null)
        private set
    /** Agent: ids of assigned customers, and their names (readable by the agent under RLS). */
    val agentCustomers = mutableStateListOf<String>()
    val customerNames = mutableStateMapOf<String, String>()
    var agentCount by mutableStateOf(0)
        private set

    var profile by mutableStateOf(UserProfile("", "", ""))
        private set
    var avatar by mutableStateOf<ImageBitmap?>(null)
        private set
    val notifications = mutableStateListOf<AppNotification>()
    /** Custom page price list (public, so_custom_features) and the customer's current pick: code → quantity. */
    val featureGroups = mutableStateListOf<FeatureGroup>()
    val features = mutableStateListOf<CustomFeature>()
    val featureSelection = mutableStateMapOf<String, Int>()
    val unreadCount: Int get() = notifications.count { !it.read }

    val currentRole: Role get() = role ?: Role.CUSTOMER
    val userId: String? get() = api.session?.userId
    val firstName: String get() = profile.name.substringBefore(' ').ifBlank { profile.email.substringBefore('@') }

    init {
        api.onSignedOut = { viewModelScope.launch { resetState() } }
        if (api.session != null) {
            viewModelScope.launch {
                try {
                    loadAccount()
                } catch (e: SupabaseApi.Error.SignedOut) {
                    resetState()
                } catch (e: Exception) {
                    // Offline at launch: keep the session, show the retry banner.
                    role = role ?: Role.CUSTOMER
                    loadFailed = true
                } finally {
                    restoring = false
                }
            }
        }
    }

    // ---- Session ----

    sealed class AuthResult {
        data object SignedIn : AuthResult()
        data object ConfirmEmail : AuthResult()
        data class Failed(val code: String?) : AuthResult()
    }

    suspend fun signIn(email: String, password: String): AuthResult = authCall {
        api.signIn(email.trim(), password)
        loadAccount()
        AuthResult.SignedIn
    }

    suspend fun signUp(name: String, email: String, password: String): AuthResult = authCall {
        val session = api.signUp(email.trim(), password, name.trim(), currentLanguage())
        if (session == null) {
            AuthResult.ConfirmEmail
        } else {
            loadAccount()
            AuthResult.SignedIn
        }
    }

    suspend fun recoverPassword(email: String): Boolean = runCatching { api.recoverPassword(email.trim()) }.isSuccess

    private suspend fun authCall(block: suspend () -> AuthResult): AuthResult = try {
        block()
    } catch (e: SupabaseApi.Error.Network) {
        AuthResult.Failed("network")
    } catch (e: SupabaseApi.Error) {
        AuthResult.Failed(e.code)
    } catch (e: Exception) {
        AuthResult.Failed(null)
    }

    fun signOut() {
        viewModelScope.launch {
            api.signOut()
            resetState()
        }
    }

    private fun resetState() {
        role = null
        selectedTab = AppTab.HOME
        listOf(products, banners, projects, requests, approvals, orders, invoices, commissions, leads, favorites, notifications, agentCustomers)
            .forEach { it.clear() }
        cart.clear()
        commissionBalance = CommissionBalance()
        referralCode = null
        customerNames.clear()
        profile = UserProfile("", "", "")
        avatar = null
        featureSelection.clear()
        loadFailed = false
    }

    private suspend fun loadAccount() {
        val session = api.session ?: throw SupabaseApi.Error.SignedOut
        val me = backend.me(session.userId)
        profile = UserProfile(me?.name.orEmpty(), session.email, me?.phone.orEmpty())
        avatar = avatarFile(session.userId).takeIf { it.exists() }?.let { BitmapFactory.decodeFile(it.path)?.asImageBitmap() }
        role = me?.role ?: Role.CUSTOMER
        refreshNow()
    }

    /** Reloads everything the current role can see. */
    fun refresh() {
        viewModelScope.launch { refreshNow() }
    }

    private suspend fun refreshNow() {
        val uid = userId ?: return
        val r = currentRole
        loading = true
        var failed = false
        suspend fun <T> load(block: suspend () -> T, apply: (T) -> Unit) {
            try {
                apply(block())
            } catch (e: Exception) {
                // SignedOut also resets the state through api.onSignedOut.
                failed = true
            }
        }
        try {
            kotlinx.coroutines.coroutineScope {
                listOf(
                    async {
                        load({
                            val list = backend.products(includeInactive = r == Role.ADMIN)
                            val rates = if (r == Role.CUSTOMER) emptyMap() else backend.commissionRates()
                            list.map { p -> rates[p.id]?.let { p.copy(commissionRate = it) } ?: p }
                        }) { products.replaceWith(it) }
                    },
                    async { load({ backend.banners() }) { banners.replaceWith(it) } },
                    async { load({ backend.projects() }) { projects.replaceWith(it) } },
                    async { load({ backend.requests() }) { requests.replaceWith(it) } },
                    async { load({ backend.featureGroups() }) { featureGroups.replaceWith(it) } },
                    async { load({ backend.features() }) { features.replaceWith(it) } },
                    async { load({ backend.notifications() }) { notifications.replaceWith(it) } },
                    async { load({ backend.orders() }) { orders.replaceWith(it) } },
                    async {
                        when (r) {
                            Role.CUSTOMER -> {
                                load({ backend.cart() }) { cart.clear(); cart.putAll(it) }
                                load({ backend.favorites() }) { favorites.replaceWith(it) }
                                load({ backend.invoices() }) { invoices.replaceWith(it) }
                            }
                            Role.AGENT -> {
                                load({ backend.commissions() }) { commissions.replaceWith(it) }
                                load({ backend.commissionBalance(uid) }) { commissionBalance = it }
                                load({ backend.referralCode(uid) }) { referralCode = it }
                                load({ backend.agentCustomerIds(uid) }) { agentCustomers.replaceWith(it) }
                                load({ backend.profileNames(agentCustomers.toList()) }) { customerNames.clear(); customerNames.putAll(it) }
                                load({ backend.leads() }) { leads.replaceWith(it) }
                            }
                            Role.ADMIN -> {
                                load({ backend.approvals() }) { approvals.replaceWith(it) }
                                load({ backend.agentCount() }) { agentCount = it }
                                load({ backend.invoices() }) { invoices.replaceWith(it) }
                            }
                        }
                    },
                ).awaitAll()
            }
            if (r == Role.AGENT) attachCommissions()
        } finally {
            loading = false
            loadFailed = failed
        }
    }

    /** Agent project cards show the commission recorded for the project's order. */
    private fun attachCommissions() {
        val byOrder = commissions.filter { it.status != CommissionStatus.REVERSED }.groupBy { it.sourceId }
        projects.replaceWith(
            projects.map { p ->
                val list = p.orderId?.let { byOrder[it] }.orEmpty()
                if (list.isEmpty()) p else p.copy(
                    commission = list.sumOf { it.commissionSen } / 100.0,
                    commissionPaid = list.all { it.status == CommissionStatus.PAID },
                )
            },
        )
    }

    // ---- Account ----

    private fun avatarFile(uid: String) = File(getApplication<Application>().filesDir, "avatar-$uid.jpg")

    sealed class ProfileResult {
        data object Saved : ProfileResult()
        data object EmailConfirmationSent : ProfileResult()
        data object Failed : ProfileResult()
    }

    suspend fun saveProfile(newValue: UserProfile): ProfileResult {
        val uid = userId ?: return ProfileResult.Failed
        return try {
            backend.updateProfile(uid, newValue.name, newValue.phone)
            var result: ProfileResult = ProfileResult.Saved
            if (!newValue.email.equals(profile.email, ignoreCase = true) && newValue.email.isNotBlank()) {
                // Supabase sends a confirmation link; the address changes once it is confirmed.
                api.updateUser(JSONObject().put("email", newValue.email.trim()))
                result = ProfileResult.EmailConfirmationSent
            }
            profile = newValue.copy(email = profile.email)
            result
        } catch (e: Exception) {
            ProfileResult.Failed
        }
    }

    /** Center-crops the picked photo to a 512 px square and stores it privately on the device. */
    fun setAvatar(uri: Uri) {
        val uid = userId ?: return
        val resolver = getApplication<Application>().contentResolver
        val source = resolver.openInputStream(uri)?.use { BitmapFactory.decodeStream(it) } ?: return
        val edge = minOf(source.width, source.height)
        val square = Bitmap.createBitmap(source, (source.width - edge) / 2, (source.height - edge) / 2, edge, edge)
        val scaled = Bitmap.createScaledBitmap(square, 512, 512, true)
        avatarFile(uid).outputStream().use { scaled.compress(Bitmap.CompressFormat.JPEG, 85, it) }
        avatar = scaled.asImageBitmap()
    }

    enum class PasswordError { TOO_SHORT, MISMATCH, WRONG_CURRENT, FAILED }

    /** Verifies the current password, then updates it through Supabase Auth. null = success. */
    suspend fun changePassword(current: String, new: String, confirm: String): PasswordError? {
        if (new.length < 8) return PasswordError.TOO_SHORT
        if (new != confirm) return PasswordError.MISMATCH
        return try {
            if (!api.verifyPassword(profile.email, current)) return PasswordError.WRONG_CURRENT
            api.updateUser(JSONObject().put("password", new))
            null
        } catch (e: Exception) {
            PasswordError.FAILED
        }
    }

    suspend fun deleteAccount(): Backend.DeleteResult {
        val result = try { backend.deleteAccount() } catch (e: Exception) { Backend.DeleteResult.Failed }
        if (result == Backend.DeleteResult.Deleted) {
            userId?.let { avatarFile(it).delete() }
            api.clearSession()
            resetState()
        }
        return result
    }

    // ---- Notifications ----

    fun markRead(notification: AppNotification) {
        val i = notifications.indexOfFirst { it.id == notification.id }
        if (i < 0 || notifications[i].read) return
        notifications[i] = notifications[i].copy(read = true)
        viewModelScope.launch { runCatching { backend.markRead(listOf(notification.id)) } }
    }

    fun markAllRead() {
        val ids = notifications.filter { !it.read }.map { it.id }
        notifications.replaceAll { it.copy(read = true) }
        viewModelScope.launch { runCatching { backend.markRead(ids) } }
    }

    // ---- Cart (so_cart_items) ----

    val cartLines: List<CartLine> by derivedStateOf {
        products.mapNotNull { p -> cart[p.id]?.takeIf { it > 0 }?.let { CartLine(p, it) } }
    }
    val cartCount: Int by derivedStateOf { cartLines.sumOf { it.quantity } }
    val cartTotal: Double by derivedStateOf { cartLines.sumOf { it.product.price * it.quantity } }
    /** What checkout charges now: full price, or 50% deposit for RM3,888+ items (the server recomputes it). */
    val cartDueNowSen: Long by derivedStateOf { cartLines.sumOf { it.product.dueNowSen * it.quantity } }

    fun addToCart(product: Product) = setQuantity(product, (cart[product.id] ?: 0) + 1)

    fun setQuantity(product: Product, quantity: Int) {
        val q = quantity.coerceIn(0, 99)
        if (q > 0) cart[product.id] = q else cart.remove(product.id)
        val uid = userId ?: return
        viewModelScope.launch { runCatching { backend.setCartQuantity(uid, product.id, q) } }
    }

    /** After a successful payment: the order now exists server-side, so empty the cart and reload orders. */
    fun checkout() {
        cart.clear()
        val uid = userId ?: return
        viewModelScope.launch {
            runCatching { backend.clearCart(uid) }
            refreshNow()
        }
    }

    fun toggleFavorite(product: Product) {
        val favorite = !favorites.remove(product.id)
        if (favorite) favorites.add(product.id)
        val uid = userId ?: return
        viewModelScope.launch { runCatching { backend.setFavorite(uid, product.id, favorite) } }
    }

    fun product(id: String): Product? = products.firstOrNull { it.id == id }
    fun project(id: String): Project? = projects.firstOrNull { it.id == id }

    // ---- Role-scoped data (rows are already filtered by RLS) ----

    val visibleProjects: List<Project> get() = projects
    val visibleRequests: List<CustomRequest> get() = requests

    /** Admin KPIs from orders (amount actually received). */
    val paidOrders: List<Order> get() = orders.filter { it.amountPaidSen > 0 }

    fun revenueByMonth(months: Int = 6): List<RevenuePoint> {
        val zone = ZoneId.systemDefault()
        val now = YearMonth.now()
        return (months - 1 downTo 0).map { back ->
            val month = now.minusMonths(back.toLong())
            val total = paidOrders
                .filter { YearMonth.from(it.createdAt.atZone(zone)) == month }
                .sumOf { it.amountPaidSen } / 100.0
            RevenuePoint(month.atDay(1), total)
        }
    }

    val commissionThisMonth: Double
        get() {
            val zone = ZoneId.systemDefault()
            val month = YearMonth.now()
            return commissions
                .filter { it.status != CommissionStatus.REVERSED && YearMonth.from(it.earnedAt.atZone(zone)) == month }
                .sumOf { it.commissionSen } / 100.0
        }

    val leadConversion: Double
        get() = if (leads.isEmpty()) 0.0 else leads.count { it.temperature == LeadTemperature.CONVERTED }.toDouble() / leads.size

    /** Admin feed: latest orders and requests. */
    val activities: List<Activity>
        get() {
            val fromOrders = orders.take(10).map {
                Activity(it.id, if (it.amountPaidSen > 0) ActivityKind.PAYMENT else ActivityKind.ORDER, it.orderNo, it.createdAt)
            }
            val fromRequests = requests.take(10).map {
                Activity(it.id, ActivityKind.REQUEST, it.title, it.date.atStartOfDay(ZoneId.systemDefault()).toInstant())
            }
            return (fromOrders + fromRequests).sortedByDescending { it.time }.take(6)
        }

    // ---- Admin ----

    suspend fun saveProduct(product: Product, isNew: Boolean): Boolean = try {
        backend.saveProduct(product, isNew)
        refreshNow()
        true
    } catch (e: Exception) {
        false
    }

    fun resolve(approval: Approval, approve: Boolean) {
        val uid = userId ?: return
        approvals.removeAll { it.id == approval.id }
        viewModelScope.launch {
            if (runCatching { backend.decideApproval(approval.id, uid, approve) }.isFailure) refreshNow()
        }
    }

    fun setStatus(request: CustomRequest, status: RequestStatus) {
        val index = requests.indexOfFirst { it.id == request.id }
        if (index >= 0) requests[index] = requests[index].copy(status = status)
        viewModelScope.launch {
            if (runCatching { backend.setRequestStatus(request.id, status) }.isFailure) refreshNow()
        }
    }

    // ---- Custom requests ----

    // ---- Feature picker ----

    fun toggleFeature(code: String) {
        if (featureSelection.remove(code) == null) featureSelection[code] = 1
    }

    fun setFeatureQty(code: String, qty: Int) {
        if (code in featureSelection) featureSelection[code] = qty.coerceIn(1, 999)
    }

    /** Selected features in price-list order. */
    val selectedFeatures: List<CustomFeature> get() = features.filter { it.code in featureSelection }

    val featureEstimate: FeatureEstimate get() = FeatureEstimate.of(features, featureSelection)

    /** [customerId] is required for agents (one of [agentCustomers]). Returns false when the server rejects it. */
    suspend fun submitRequest(
        timeline: Timeline?,
        details: String,
        customerId: String?,
        budgetMin: Long? = null,
        budgetMax: Long? = null,
    ): Boolean {
        val uid = userId ?: return false
        val picked = selectedFeatures
        val title = picked.firstOrNull()?.let { first ->
            if (picked.size == 1) first.name.current else "${first.name.current} +${picked.size - 1}"
        } ?: details.lineSequence().firstOrNull { it.isNotBlank() }.orEmpty().take(80).ifBlank { "—" }
        val items = picked.associate { it.code to (featureSelection[it.code] ?: 1) }
        return try {
            backend.submitRequest(uid, currentRole, customerId, title, picked.firstOrNull()?.serviceType ?: ServiceType.SYSTEM,
                items, timeline, details, budgetMin, budgetMax)
            featureSelection.clear()
            requests.replaceWith(backend.requests())
            true
        } catch (e: Exception) {
            false
        }
    }

    // ---- Test / preview support ----

    /** Fills the state without a network session (Paparazzi screenshots only). */
    fun loadPreview(
        role: Role,
        profile: UserProfile,
        products: List<Product>,
        projects: List<Project>,
        requests: List<CustomRequest>,
        orders: List<Order> = emptyList(),
        notifications: List<AppNotification> = emptyList(),
        leads: List<Lead> = emptyList(),
        approvals: List<Approval> = emptyList(),
        commissions: List<Commission> = emptyList(),
        balance: CommissionBalance = CommissionBalance(),
        referralCode: String? = null,
        featureGroups: List<FeatureGroup> = emptyList(),
        features: List<CustomFeature> = emptyList(),
        selection: Map<String, Int> = emptyMap(),
    ) {
        this.featureGroups.replaceWith(featureGroups)
        this.features.replaceWith(features)
        this.featureSelection.clear()
        this.featureSelection.putAll(selection)
        this.role = role
        this.profile = profile
        this.products.replaceWith(products)
        this.projects.replaceWith(projects)
        this.requests.replaceWith(requests)
        this.orders.replaceWith(orders)
        this.notifications.replaceWith(notifications)
        this.leads.replaceWith(leads)
        this.approvals.replaceWith(approvals)
        this.commissions.replaceWith(commissions)
        this.commissionBalance = balance
        this.referralCode = referralCode
        restoring = false
    }

    fun clearForPreview() = resetState().also { restoring = false }

    private companion object {
        const val KEY_NOTIFICATIONS = "notifications"
    }
}

private fun <T> MutableList<T>.replaceWith(items: List<T>) {
    clear()
    addAll(items)
}
