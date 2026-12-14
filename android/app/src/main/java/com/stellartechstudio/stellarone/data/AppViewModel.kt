package com.stellartechstudio.stellarone.data

import android.app.Application
import android.content.Context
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

    val currentRole: Role get() = role ?: Role.CUSTOMER
    val displayName: String get() = currentRole.demoName
    val firstName: String get() = displayName.substringBefore(' ')

    // ---- Session ----

    fun signIn(newRole: Role) {
        selectedTab = AppTab.HOME
        role = newRole
        prefs.edit { putString(KEY_ROLE, newRole.name) }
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
