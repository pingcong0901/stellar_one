package com.stellartechstudio.stellarone

import android.app.Application
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.lifecycle.ViewModelStore
import androidx.lifecycle.ViewModelStoreOwner
import androidx.lifecycle.viewmodel.compose.LocalViewModelStoreOwner
import app.cash.paparazzi.DeviceConfig
import app.cash.paparazzi.Paparazzi
import com.android.resources.NightMode
import com.stellartechstudio.stellarone.data.AppTab
import com.stellartechstudio.stellarone.data.AppViewModel
import com.stellartechstudio.stellarone.data.CommissionBalance
import com.stellartechstudio.stellarone.data.Role
import com.stellartechstudio.stellarone.ui.StellarApp
import com.stellartechstudio.stellarone.ui.custom.FeatureGroupScreen
import com.stellartechstudio.stellarone.ui.custom.RequestsScreen
import com.stellartechstudio.stellarone.ui.home.NotificationsScreen
import com.stellartechstudio.stellarone.ui.me.ChangePasswordScreen
import com.stellartechstudio.stellarone.ui.me.ProfileScreen
import com.stellartechstudio.stellarone.ui.projects.ProjectDetailScreen
import com.stellartechstudio.stellarone.ui.theme.StellarTheme
import org.junit.Rule
import org.junit.Test
import org.junit.runner.RunWith
import org.junit.runners.Parameterized
import com.stellartechstudio.stellarone.ui.custom.SelectedFeaturesCard
import com.stellartechstudio.stellarone.ui.theme.Dimens
import androidx.compose.ui.Modifier
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.Box

/**
 * Renders every role × tab in light/dark and zh/en/ms without an emulator.
 * Record: ./gradlew recordPaparazziDebug — images land in app/src/test/snapshots.
 */
@RunWith(Parameterized::class)
class ScreenshotTest(private val night: Boolean, private val locale: String) {

    companion object {
        @JvmStatic
        @Parameterized.Parameters(name = "night={0},locale={1}")
        fun params() = listOf(
            arrayOf(false, "zh"),
            arrayOf(true, "en"),
            arrayOf(false, "ms"),
        )
    }

    @get:Rule
    val paparazzi = Paparazzi(
        deviceConfig = DeviceConfig.PIXEL_6.copy(
            nightMode = if (night) NightMode.NIGHT else NightMode.NOTNIGHT,
            locale = locale,
            softButtons = false,
        ),
        theme = "android:Theme.Material.Light.NoActionBar",
        maxPercentDifference = 0.1,
    )

    private fun app(role: Role?, tab: AppTab = AppTab.HOME): AppViewModel {
        val ctx = paparazzi.context
        val app = object : Application() { init { attachBaseContext(ctx) } }
        return AppViewModel(app).apply {
            if (role == null) {
                clearForPreview()
            } else {
                loadPreview(
                    role = role,
                    profile = PreviewData.profile(role),
                    products = PreviewData.products,
                    projects = PreviewData.projects,
                    requests = PreviewData.requests,
                    orders = PreviewData.orders,
                    leads = if (role == Role.AGENT) PreviewData.leads else emptyList(),
                    approvals = if (role == Role.ADMIN) PreviewData.approvals else emptyList(),
                    commissions = if (role == Role.AGENT) PreviewData.commissions else emptyList(),
                    balance = CommissionBalance(pendingSen = 15_000, availableSen = 14_500, canRequestPayout = true),
                    referralCode = if (role == Role.AGENT) "DANIEL88" else null,
                    featureGroups = PreviewData.featureGroups,
                    features = PreviewData.features,
                    selection = if (role == Role.CUSTOMER) PreviewData.selection else emptyMap(),
                )
            }
            selectedTab = tab
        }
    }

    @Composable
    private fun Host(vm: AppViewModel) {
        val owner = object : ViewModelStoreOwner { override val viewModelStore = ViewModelStore() }
        CompositionLocalProvider(
            LocalViewModelStoreOwner provides owner,
            androidx.compose.ui.platform.LocalInspectionMode provides true,
        ) {
            StellarTheme(darkTheme = night) { StellarApp(vm) }
        }
    }

    @Composable
    private fun Page(vm: AppViewModel, content: @Composable (androidx.navigation.NavHostController) -> Unit) {
        val owner = object : ViewModelStoreOwner { override val viewModelStore = ViewModelStore() }
        val registry = object : androidx.activity.result.ActivityResultRegistryOwner {
            override val activityResultRegistry = object : androidx.activity.result.ActivityResultRegistry() {
                override fun <I, O> onLaunch(
                    requestCode: Int,
                    contract: androidx.activity.result.contract.ActivityResultContract<I, O>,
                    input: I,
                    options: androidx.core.app.ActivityOptionsCompat?,
                ) = Unit
            }
        }
        CompositionLocalProvider(
            LocalViewModelStoreOwner provides owner,
            androidx.activity.compose.LocalActivityResultRegistryOwner provides registry,
            androidx.compose.ui.platform.LocalInspectionMode provides true,
        ) {
            StellarTheme(darkTheme = night) {
                androidx.compose.material3.Surface(color = androidx.compose.material3.MaterialTheme.colorScheme.background) {
                    content(androidx.navigation.compose.rememberNavController())
                }
            }
        }
    }

    @Test fun pages() {
        val vm = app(Role.CUSTOMER)
        paparazzi.snapshot(name = "project_detail") { Page(vm) { ProjectDetailScreen(vm, "p1", onBack = {}) } }
        paparazzi.snapshot(name = "profile") { Page(vm) { ProfileScreen(vm, it, onBack = {}) } }
        paparazzi.snapshot(name = "password") { Page(vm) { ChangePasswordScreen(vm, onBack = {}) } }
        paparazzi.snapshot(name = "notifications") { Page(vm) { NotificationsScreen(vm, onBack = {}) } }
        paparazzi.snapshot(name = "requests") { Page(vm) { RequestsScreen(vm, onBack = {}) } }
        paparazzi.snapshot(name = "feature_group") { Page(vm) { FeatureGroupScreen(vm, "app", onOpen = {}, onBack = {}) } }
        paparazzi.snapshot(name = "feature_detail") { Page(vm) { com.stellartechstudio.stellarone.ui.custom.FeatureDetailScreen(vm, "des-app-ui", onBack = {}) } }
        paparazzi.snapshot(name = "feature_selection") {
            Page(vm) {
                Box(Modifier.padding(Dimens.screenPadding)) {
                    SelectedFeaturesCard(vm)
                }
            }
        }
        val invoice = com.stellartechstudio.stellarone.data.Invoice(
            "i1", "INV-20261222-0001", "o1", 194_400, "deposit_50", "issued", "STELLAR TECH STUDIO", "202603215560",
            java.time.Instant.parse("2026-12-22T08:30:00Z"), subtotalExclTaxSen = 194_400,
        )
        paparazzi.snapshot(name = "receipt") {
            Page(vm) {
                val context = androidx.compose.ui.platform.LocalContext.current
                Box(Modifier.padding(Dimens.screenPadding)) {
                    com.stellartechstudio.stellarone.ui.me.ReceiptCard(
                        com.stellartechstudio.stellarone.ui.me.buildReceipt(context, invoice, PreviewData.orders.first(), "Demo Customer", "demo@example.com"),
                    )
                }
            }
        }
        paparazzi.snapshot(name = "orders") { Page(vm) { com.stellartechstudio.stellarone.ui.me.OrdersScreen(vm, onBack = {}) } }
        val admin = app(Role.ADMIN)
        paparazzi.snapshot(name = "product_editor") { Page(admin) { com.stellartechstudio.stellarone.ui.shop.ProductEditorScreen(admin, productId = admin.products.first().id, onBack = {}) } }
        val agent = app(Role.AGENT)
        paparazzi.snapshot(name = "wallet") { Page(agent) { com.stellartechstudio.stellarone.ui.me.WalletScreen(agent, onBack = {}) } }
    }

    @Test fun login() = paparazzi.snapshot { Host(app(null)) }

    @Test fun roles() {
        Role.entries.forEach { role ->
            AppTab.entries.forEach { tab ->
                paparazzi.snapshot(name = "${role.name.lowercase()}_${tab.name.lowercase()}") { Host(app(role, tab)) }
            }
        }
    }
}
