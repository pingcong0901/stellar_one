package com.stellartechstudio.stellarone

import android.os.Bundle
import androidx.activity.compose.setContent
import androidx.activity.enableEdgeToEdge
import androidx.appcompat.app.AppCompatActivity
import androidx.core.splashscreen.SplashScreen.Companion.installSplashScreen
import com.stellartechstudio.stellarone.data.Appearance
import com.stellartechstudio.stellarone.ui.StellarApp
import com.stellartechstudio.stellarone.ui.theme.StellarTheme

/**
 * AppCompatActivity (not ComponentActivity) so that the native per-app language
 * set through AppCompatDelegate.setApplicationLocales works on every Android version.
 */
class MainActivity : AppCompatActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        installSplashScreen()
        Appearance.apply(Appearance.load(this))
        enableEdgeToEdge()
        super.onCreate(savedInstanceState)
        setContent {
            StellarTheme {
                StellarApp()
            }
        }
    }
}
