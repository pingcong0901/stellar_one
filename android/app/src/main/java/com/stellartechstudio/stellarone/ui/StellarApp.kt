package com.stellartechstudio.stellarone.ui

import com.stellartechstudio.stellarone.ui.custom.FeatureDetailScreen
import com.stellartechstudio.stellarone.ui.custom.FeatureGroupScreen
import androidx.compose.animation.AnimatedContent
import androidx.compose.animation.fadeIn
import androidx.compose.animation.fadeOut
import androidx.compose.animation.togetherWith
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.ui.unit.dp
import androidx.compose.foundation.layout.padding
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.outlined.AccountCircle
import androidx.compose.material.icons.outlined.AutoAwesome
import androidx.compose.material.icons.outlined.Home
import androidx.compose.material.icons.outlined.Layers
import androidx.compose.material.icons.outlined.ShoppingBag
import androidx.compose.material.icons.rounded.AccountCircle
import androidx.compose.material.icons.rounded.AutoAwesome
import androidx.compose.material.icons.rounded.Home
import androidx.compose.material.icons.rounded.Layers
import androidx.compose.material.icons.rounded.ShoppingBag
import androidx.compose.material3.Badge
import androidx.compose.material3.BadgedBox
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.NavigationBar
import androidx.compose.material3.NavigationBarItem
import androidx.compose.material3.NavigationBarItemDefaults
import androidx.compose.material3.Scaffold
import androidx.compose.material3.Surface
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.remember
import androidx.compose.ui.platform.LocalConfiguration
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.res.stringResource
import androidx.lifecycle.viewmodel.compose.viewModel
import androidx.navigation.NavHostController
import androidx.navigation.compose.NavHost
import androidx.navigation.compose.composable
import androidx.navigation.compose.rememberNavController
import com.stellartechstudio.stellarone.R
import com.stellartechstudio.stellarone.data.AppTab
import com.stellartechstudio.stellarone.data.AppViewModel
import com.stellartechstudio.stellarone.data.Role
import com.stellartechstudio.stellarone.ui.custom.CustomScreen
import com.stellartechstudio.stellarone.ui.custom.RequestsScreen
import com.stellartechstudio.stellarone.ui.home.NotificationsScreen
import com.stellartechstudio.stellarone.ui.me.ChangePasswordScreen
import com.stellartechstudio.stellarone.ui.me.ProfileScreen
import com.stellartechstudio.stellarone.ui.home.HomeScreen
import com.stellartechstudio.stellarone.ui.login.LoginScreen
import com.stellartechstudio.stellarone.ui.me.ComingSoonScreen
import com.stellartechstudio.stellarone.ui.me.MeScreen
import com.stellartechstudio.stellarone.ui.projects.ProjectDetailScreen
import com.stellartechstudio.stellarone.ui.projects.ProjectsScreen
import com.stellartechstudio.stellarone.ui.shop.CartScreen
import com.stellartechstudio.stellarone.ui.shop.ProductDetailScreen
import com.stellartechstudio.stellarone.ui.shop.ProductEditorScreen
import com.stellartechstudio.stellarone.ui.shop.ShopScreen

/** Routes pushed on top of the tab shell. */
object Routes {
    const val MAIN = "main"
    const val CART = "cart"
    const val NOTIFICATIONS = "notifications"
    const val PROFILE = "profile"
    const val PASSWORD = "password"
    const val REQUESTS = "requests"
    const val ORDERS = "orders"
    const val INVOICES = "invoices"
    const val INVOICE = "invoice/{id}"
    fun invoice(id: String) = "invoice/$id"
    const val FAVORITES = "favorites"
    const val WALLET = "wallet"
    fun product(id: String) = "product/$id"
    fun project(id: String) = "project/$id"
    fun featureGroup(code: String) = "features/$code"
    fun feature(code: String) = "feature/$code"
    const val NEW_PRODUCT = "product-editor"
    fun editProduct(id: String) = "product-editor/$id"
    fun comingSoon(titleRes: Int) = "soon/$titleRes"
}

@Composable
fun StellarApp(vm: AppViewModel = viewModel()) {
    // Keep java.util formatting (dates, numbers) in step with the per-app language.
    val locale = LocalConfiguration.current.locales[0]
    remember(locale) { java.util.Locale.setDefault(locale); locale }
    Surface(color = MaterialTheme.colorScheme.background) {
        AnimatedContent(
            targetState = when {
                vm.restoring -> 0
                vm.role == null -> 1
                else -> 2
            },
            transitionSpec = { fadeIn() togetherWith fadeOut() },
            label = "session",
        ) { state ->
            when (state) {
                0 -> androidx.compose.foundation.layout.Box(
                    androidx.compose.ui.Modifier.fillMaxSize(),
                    contentAlignment = androidx.compose.ui.Alignment.Center,
                ) { com.stellartechstudio.stellarone.ui.components.BrandMark(64.dp) }
                1 -> LoginScreen(vm)
                else -> SignedInApp(vm)
            }
        }
    }
}

@Composable
private fun SignedInApp(vm: AppViewModel) {
    val nav = rememberNavController()
    NavHost(nav, startDestination = Routes.MAIN) {
        composable(Routes.MAIN) { MainTabs(vm, nav) }
        composable(Routes.CART) { CartScreen(vm, onBack = nav::popBackStack) }
        composable("product/{id}") { entry ->
            ProductDetailScreen(vm, entry.arguments?.getString("id").orEmpty(), nav, onBack = nav::popBackStack)
        }
        composable("project/{id}") { entry ->
            ProjectDetailScreen(vm, entry.arguments?.getString("id").orEmpty(), onBack = nav::popBackStack)
        }
        composable(Routes.NOTIFICATIONS) { NotificationsScreen(vm, onBack = nav::popBackStack) }
        composable(Routes.PROFILE) { ProfileScreen(vm, nav, onBack = nav::popBackStack) }
        composable(Routes.PASSWORD) { ChangePasswordScreen(vm, onBack = nav::popBackStack) }
        composable("features/{code}") { entry ->
            FeatureGroupScreen(vm, entry.arguments?.getString("code").orEmpty(), onOpen = { nav.navigate(Routes.feature(it)) }, onBack = nav::popBackStack)
        }
        composable("feature/{code}") { entry ->
            FeatureDetailScreen(vm, entry.arguments?.getString("code").orEmpty(), onBack = nav::popBackStack)
        }
        composable(Routes.NEW_PRODUCT) { ProductEditorScreen(vm, productId = null, onBack = nav::popBackStack) }
        composable("product-editor/{id}") { entry ->
            ProductEditorScreen(vm, productId = entry.arguments?.getString("id"), onBack = nav::popBackStack)
        }
        composable(Routes.REQUESTS) { RequestsScreen(vm, onBack = nav::popBackStack) }
        composable(Routes.ORDERS) { com.stellartechstudio.stellarone.ui.me.OrdersScreen(vm, onBack = nav::popBackStack) }
        composable(Routes.INVOICES) {
            com.stellartechstudio.stellarone.ui.me.InvoicesScreen(vm, onOpen = { nav.navigate(Routes.invoice(it)) }, onBack = nav::popBackStack)
        }
        composable(Routes.INVOICE) { entry ->
            com.stellartechstudio.stellarone.ui.me.InvoiceDetailScreen(vm, entry.arguments?.getString("id").orEmpty(), onBack = nav::popBackStack)
        }
        composable(Routes.FAVORITES) { com.stellartechstudio.stellarone.ui.me.FavoritesScreen(vm, nav, onBack = nav::popBackStack) }
        composable(Routes.WALLET) { com.stellartechstudio.stellarone.ui.me.WalletScreen(vm, onBack = nav::popBackStack) }
        composable("soon/{title}") { entry ->
            val title = entry.arguments?.getString("title")?.toIntOrNull() ?: R.string.common_coming_soon
            ComingSoonScreen(title, onBack = nav::popBackStack)
        }
    }
}

private data class TabItem(val tab: AppTab, val label: Int, val selected: ImageVector, val unselected: ImageVector)

private val tabs = listOf(
    TabItem(AppTab.HOME, R.string.tab_home, Icons.Rounded.Home, Icons.Outlined.Home),
    TabItem(AppTab.SHOP, R.string.tab_shop, Icons.Rounded.ShoppingBag, Icons.Outlined.ShoppingBag),
    TabItem(AppTab.CUSTOM, R.string.tab_custom, Icons.Rounded.AutoAwesome, Icons.Outlined.AutoAwesome),
    TabItem(AppTab.PROJECTS, R.string.tab_projects, Icons.Rounded.Layers, Icons.Outlined.Layers),
    TabItem(AppTab.ME, R.string.tab_me, Icons.Rounded.AccountCircle, Icons.Outlined.AccountCircle),
)

/** The five pages shared by every role. Each page renders role-specific content. */
@Composable
private fun MainTabs(vm: AppViewModel, nav: NavHostController) {
    Scaffold(
        containerColor = MaterialTheme.colorScheme.background,
        bottomBar = {
            NavigationBar(containerColor = MaterialTheme.colorScheme.background, tonalElevation = androidx.compose.ui.unit.Dp(0f)) {
                tabs.forEach { item ->
                    val selected = vm.selectedTab == item.tab
                    NavigationBarItem(
                        selected = selected,
                        onClick = { vm.selectedTab = item.tab },
                        icon = {
                            val badge = if (item.tab == AppTab.SHOP && vm.currentRole == Role.CUSTOMER) vm.cartCount else 0
                            BadgedBox(badge = { if (badge > 0) Badge { Text("$badge") } }) {
                                Icon(if (selected) item.selected else item.unselected, contentDescription = null)
                            }
                        },
                        label = { Text(stringResource(item.label)) },
                        colors = NavigationBarItemDefaults.colors(
                            selectedIconColor = MaterialTheme.colorScheme.onPrimary,
                            indicatorColor = MaterialTheme.colorScheme.primary,
                            selectedTextColor = MaterialTheme.colorScheme.onSurface,
                            unselectedIconColor = MaterialTheme.colorScheme.onSurfaceVariant,
                            unselectedTextColor = MaterialTheme.colorScheme.onSurfaceVariant,
                        ),
                    )
                }
            }
        },
    ) { padding ->
        Box(Modifier.fillMaxSize().padding(bottom = padding.calculateBottomPadding())) {
            when (vm.selectedTab) {
                AppTab.HOME -> HomeScreen(vm, nav)
                AppTab.SHOP -> ShopScreen(vm, nav)
                AppTab.CUSTOM -> CustomScreen(vm, nav)
                AppTab.PROJECTS -> ProjectsScreen(vm, nav)
                AppTab.ME -> MeScreen(vm, nav)
            }
            if (vm.loadFailed) {
                // Data could not be loaded (offline / server error): offer a retry instead of showing stale demo data.
                androidx.compose.material3.Surface(
                    onClick = vm::refresh,
                    shape = androidx.compose.foundation.shape.CircleShape,
                    color = MaterialTheme.colorScheme.inverseSurface,
                    contentColor = MaterialTheme.colorScheme.inverseOnSurface,
                    modifier = Modifier.align(androidx.compose.ui.Alignment.BottomCenter).padding(16.dp),
                ) {
                    Text(
                        stringResource(R.string.common_network) + "  ·  " + stringResource(R.string.common_retry),
                        style = MaterialTheme.typography.labelLarge,
                        modifier = Modifier.padding(horizontal = 20.dp, vertical = 12.dp),
                    )
                }
            }
        }
    }
}
