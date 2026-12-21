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
import com.stellartechstudio.stellarone.data.Role
import com.stellartechstudio.stellarone.ui.StellarApp
import com.stellartechstudio.stellarone.ui.custom.AIAdvisorScreen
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
            if (role == null) signOut() else signIn(role)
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
        paparazzi.snapshot(name = "ai_advisor") { Page(vm) { AIAdvisorScreen(vm, onBack = {}) } }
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
