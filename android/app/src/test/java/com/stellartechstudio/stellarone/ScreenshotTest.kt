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
        CompositionLocalProvider(LocalViewModelStoreOwner provides owner) {
            StellarTheme(darkTheme = night) { StellarApp(vm) }
        }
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
