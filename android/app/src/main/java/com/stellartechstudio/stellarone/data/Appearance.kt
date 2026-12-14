package com.stellartechstudio.stellarone.data

import android.content.Context
import androidx.appcompat.app.AppCompatDelegate
import androidx.core.content.edit

/** Light / dark / follow-system, applied natively through AppCompat night mode. */
object Appearance {
    private const val KEY = "appearance"

    fun load(context: Context): AppearanceMode =
        context.getSharedPreferences("stellar", Context.MODE_PRIVATE).getString(KEY, null)
            ?.let { runCatching { AppearanceMode.valueOf(it) }.getOrNull() } ?: AppearanceMode.SYSTEM

    fun save(context: Context, mode: AppearanceMode) {
        context.getSharedPreferences("stellar", Context.MODE_PRIVATE).edit { putString(KEY, mode.name) }
        apply(mode)
    }

    fun apply(mode: AppearanceMode) {
        if (AppCompatDelegate.getDefaultNightMode() != mode.nightMode) {
            AppCompatDelegate.setDefaultNightMode(mode.nightMode)
        }
    }
}
