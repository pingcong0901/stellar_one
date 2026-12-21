package com.stellartechstudio.stellarone.ui.components

import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.SegmentedButton
import androidx.compose.material3.SegmentedButtonDefaults
import androidx.compose.material3.SingleChoiceSegmentedButtonRow
import androidx.compose.foundation.text.BasicText
import androidx.compose.foundation.text.TextAutoSize
import androidx.compose.material3.LocalContentColor
import androidx.compose.ui.unit.sp
import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import androidx.compose.ui.hapticfeedback.HapticFeedbackType
import androidx.compose.ui.platform.LocalHapticFeedback
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.text.style.TextOverflow
import com.stellartechstudio.stellarone.R

/** Native Material 3 segmented filter bar: joined capsule, monochrome selection. */
@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun <T> SegmentedBar(
    options: List<T>,
    selected: T,
    onSelect: (T) -> Unit,
    modifier: Modifier = Modifier,
    label: @Composable (T) -> String,
) {
    val haptics = LocalHapticFeedback.current
    val scheme = MaterialTheme.colorScheme
    SingleChoiceSegmentedButtonRow(modifier.fillMaxWidth()) {
        options.forEachIndexed { index, option ->
            SegmentedButton(
                selected = option == selected,
                onClick = {
                    if (option != selected) haptics.performHapticFeedback(HapticFeedbackType.TextHandleMove)
                    onSelect(option)
                },
                shape = SegmentedButtonDefaults.itemShape(index, options.size),
                icon = {},
                colors = SegmentedButtonDefaults.colors(
                    activeContainerColor = scheme.primary,
                    activeContentColor = scheme.onPrimary,
                    activeBorderColor = scheme.primary,
                    inactiveContainerColor = scheme.surfaceContainer,
                    inactiveContentColor = scheme.onSurface,
                    inactiveBorderColor = scheme.outlineVariant,
                ),
                label = {
                    // Shrinks long labels (e.g. Malay) to fit, like UISegmentedControl.
                    val style = MaterialTheme.typography.labelMedium
                    BasicText(
                        label(option),
                        style = style.copy(color = LocalContentColor.current),
                        maxLines = 1,
                        overflow = TextOverflow.Ellipsis,
                        autoSize = TextAutoSize.StepBased(minFontSize = 9.sp, maxFontSize = style.fontSize),
                    )
                },
            )
        }
    }
}

/** "All" followed by every value, for optional filters. */
@Composable
fun <T : Any> SegmentedFilter(
    values: List<T>,
    selected: T?,
    onSelect: (T?) -> Unit,
    modifier: Modifier = Modifier,
    label: @Composable (T) -> String,
) {
    val all = stringResource(R.string.common_all)
    SegmentedBar(listOf<T?>(null) + values, selected, onSelect, modifier) { it?.let { value -> label(value) } ?: all }
}
