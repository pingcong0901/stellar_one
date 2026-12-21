package com.stellartechstudio.stellarone.data

import android.app.Application
import android.content.Context
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.net.Uri
import androidx.compose.ui.graphics.ImageBitmap
import androidx.compose.ui.graphics.asImageBitmap
import java.io.File
import androidx.compose.runtime.derivedStateOf
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateListOf
import androidx.compose.runtime.mutableStateMapOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import androidx.core.content.edit
import androidx.lifecycle.AndroidViewModel
import java.time.LocalDate
import java.util.UUID

class AppViewModel(application: Application) : AndroidViewModel(application) {
    private val prefs = application.getSharedPreferences("stellar", Context.MODE_PRIVATE)

    /** null = signed out. */
    var role by mutableStateOf(prefs.getString(KEY_ROLE, null)?.let { runCatching { Role.valueOf(it) }.getOrNull() })
        private set
    var selectedTab by mutableStateOf(AppTab.HOME)
    var notificationsEnabled by mutableStateOf(true)

    var appearance by mutableStateOf(Appearance.load(application))
        private set

    fun changeAppearance(mode: AppearanceMode) {
        appearance = mode
        Appearance.save(getApplication(), mode)
    }

    val products = mutableStateListOf<Product>().apply { addAll(MockData.products) }
    val projects = mutableStateListOf<Project>().apply { addAll(MockData.projects) }
    val requests = mutableStateListOf<CustomRequest>().apply { addAll(MockData.requests) }
    val approvals = mutableStateListOf<Approval>().apply { addAll(MockData.approvals) }
    val favorites = mutableStateListOf<String>()
    private val cart = mutableStateMapOf<String, Int>()

    var profile by mutableStateOf(UserProfile("", "", ""))
        private set
    var avatar by mutableStateOf<ImageBitmap?>(null)
        private set
    val notifications = mutableStateListOf<AppNotification>()
    /** Brief handed from the AI advisor to the request form. */
    var customDraft by mutableStateOf<AIBrief?>(null)
    val unreadCount: Int get() = notifications.count { !it.read }

    init {
        loadAccount()
    }

    val currentRole: Role get() = role ?: Role.CUSTOMER
    /** Demo identity used for role-scoped data (projects, requests). */
    val displayName: String get() = currentRole.demoName
    val firstName: String get() = profile.name.substringBefore(' ')

    // ---- Account (local until the backend is connected) ----

    private val avatarFile: File get() = File(getApplication<Application>().filesDir, "avatar-${currentRole.name.lowercase()}.jpg")

    private fun loadAccount() {
        val key = "profile.${currentRole.name}"
        profile = UserProfile(
            name = prefs.getString("$key.name", null) ?: currentRole.demoName,
            email = prefs.getString("$key.email", null) ?: currentRole.demoEmail,
            phone = prefs.getString("$key.phone", null) ?: "+60 12-345 6789",
        )
        avatar = avatarFile.takeIf { it.exists() }?.let { BitmapFactory.decodeFile(it.path)?.asImageBitmap() }
        notifications.clear()
        notifications.addAll(MockData.notifications(currentRole))
    }

    fun saveProfile(newValue: UserProfile) {
        profile = newValue
        val key = "profile.${currentRole.name}"
        prefs.edit {
            putString("$key.name", newValue.name)
            putString("$key.email", newValue.email)
            putString("$key.phone", newValue.phone)
        }
    }

    /** Center-crops the picked photo to a 512 px square and stores it privately. */
    fun setAvatar(uri: Uri) {
        val resolver = getApplication<Application>().contentResolver
        val source = resolver.openInputStream(uri)?.use { BitmapFactory.decodeStream(it) } ?: return
        val edge = minOf(source.width, source.height)
        val square = Bitmap.createBitmap(source, (source.width - edge) / 2, (source.height - edge) / 2, edge, edge)
        val scaled = Bitmap.createScaledBitmap(square, 512, 512, true)
        avatarFile.outputStream().use { scaled.compress(Bitmap.CompressFormat.JPEG, 85, it) }
        avatar = scaled.asImageBitmap()
    }

    enum class PasswordError { TOO_SHORT, MISMATCH }

    /** Validates locally; the real update will call the auth backend. */
    fun changePassword(current: String, new: String, confirm: String): PasswordError? = when {
        new.length < 8 -> PasswordError.TOO_SHORT
        new != confirm -> PasswordError.MISMATCH
        else -> null
    }

    // ---- Notifications ----

    fun markRead(notification: AppNotification) {
        val i = notifications.indexOfFirst { it.id == notification.id }
        if (i >= 0) notifications[i] = notifications[i].copy(read = true)
    }

    fun markAllRead() {
        notifications.replaceAll { it.copy(read = true) }
    }

    // ---- Session ----

    fun signIn(newRole: Role) {
        selectedTab = AppTab.HOME
        role = newRole
        prefs.edit { putString(KEY_ROLE, newRole.name) }
        loadAccount()
    }

    fun signOut() {
        cart.clear()
        role = null
        prefs.edit { remove(KEY_ROLE) }
    }

    // ---- Role-scoped data ----

    val visibleProjects: List<Project>
        get() = when (currentRole) {
            Role.ADMIN -> projects
            Role.AGENT -> projects.filter { it.agent == displayName }
            Role.CUSTOMER -> projects.filter { it.client == displayName }
        }

    val visibleRequests: List<CustomRequest>
        get() = when (currentRole) {
            Role.ADMIN -> requests
            Role.AGENT -> requests.filter { it.agent == displayName }
            Role.CUSTOMER -> requests.filter { it.client == displayName }
        }

    // ---- Cart ----

    val cartLines: List<CartLine> by derivedStateOf {
        products.mapNotNull { p -> cart[p.id]?.takeIf { it > 0 }?.let { CartLine(p, it) } }
    }
    val cartCount: Int by derivedStateOf { cart.values.sum() }
    val cartTotal: Double by derivedStateOf { cartLines.sumOf { it.product.price * it.quantity } }

    fun addToCart(product: Product) {
        cart[product.id] = (cart[product.id] ?: 0) + 1
    }

    fun setQuantity(product: Product, quantity: Int) {
        if (quantity > 0) cart[product.id] = quantity else cart.remove(product.id)
    }

    fun checkout() = cart.clear()

    fun toggleFavorite(product: Product) {
        if (!favorites.remove(product.id)) favorites.add(product.id)
    }

    fun product(id: String): Product? = products.firstOrNull { it.id == id }
    fun project(id: String): Project? = projects.firstOrNull { it.id == id }

    // ---- Admin ----

    fun upsert(product: Product) {
        val index = products.indexOfFirst { it.id == product.id }
        if (index >= 0) products[index] = product else products.add(0, product)
    }

    fun newProductId(): String = UUID.randomUUID().toString()

    fun resolve(approval: Approval) {
        approvals.removeAll { it.id == approval.id }
    }

    fun setStatus(request: CustomRequest, status: RequestStatus) {
        val index = requests.indexOfFirst { it.id == request.id }
        if (index >= 0) requests[index] = requests[index].copy(status = status)
    }

    // ---- Custom requests ----

    fun submitRequest(type: ServiceType, budget: String, details: String, client: String?) {
        val title = details.lineSequence().first().take(40)
        requests.add(
            0,
            CustomRequest(
                id = UUID.randomUUID().toString(),
                title = title,
                client = client?.takeIf { it.isNotBlank() } ?: displayName,
                agent = if (currentRole == Role.AGENT) displayName else null,
                type = type,
                budget = budget,
                status = RequestStatus.NEW,
                date = LocalDate.now(),
            ),
        )
    }

    private companion object {
        const val KEY_ROLE = "role"
    }
}
