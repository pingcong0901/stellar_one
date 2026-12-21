package com.stellartechstudio.stellarone.ui.components

import android.icu.text.CompactDecimalFormat
import android.text.format.DateUtils
import java.text.NumberFormat
import java.time.Instant
import java.time.LocalDate
import java.time.format.DateTimeFormatter
import java.time.format.FormatStyle
import java.util.Locale

object Format {
    fun money(amount: Double): String =
        "RM " + NumberFormat.getIntegerInstance(Locale.getDefault()).format(amount)

    /** Integer sen → "RM 1,888" (or "RM 1,888.50" when there are cents). */
    fun sen(amount: Long): String {
        val f = NumberFormat.getNumberInstance(Locale.getDefault()).apply {
            minimumFractionDigits = if (amount % 100 == 0L) 0 else 2
            maximumFractionDigits = 2
        }
        return "RM " + f.format(amount / 100.0)
    }

    fun compactMoney(amount: Double): String =
        "RM " + CompactDecimalFormat.getInstance(Locale.getDefault(), CompactDecimalFormat.CompactStyle.SHORT)
            .apply { maximumFractionDigits = 1 }
            .format(amount)

    fun percent(value: Double): String = NumberFormat.getPercentInstance(Locale.getDefault()).format(value)

    fun date(date: LocalDate): String =
        date.format(DateTimeFormatter.ofLocalizedDate(FormatStyle.MEDIUM).withLocale(Locale.getDefault()))

    fun relative(instant: Instant): String =
        DateUtils.getRelativeTimeSpanString(instant.toEpochMilli(), System.currentTimeMillis(), DateUtils.MINUTE_IN_MILLIS).toString()

    fun initials(name: String): String =
        name.split(' ').filter { it.isNotEmpty() }.take(2).joinToString("") { it.first().uppercase() }
}
