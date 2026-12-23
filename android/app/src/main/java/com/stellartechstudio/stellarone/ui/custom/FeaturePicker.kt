package com.stellartechstudio.stellarone.ui.custom

import androidx.compose.animation.animateColorAsState
import androidx.compose.foundation.background
import androidx.compose.foundation.verticalScroll
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.navigationBarsPadding
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.rounded.Chat
import androidx.compose.material.icons.rounded.Add
import androidx.compose.material.icons.rounded.AutoAwesome
import androidx.compose.material.icons.rounded.Brush
import androidx.compose.material.icons.rounded.Build
import androidx.compose.material.icons.rounded.Campaign
import androidx.compose.material.icons.rounded.Check
import androidx.compose.material.icons.rounded.Cloud
import androidx.compose.material.icons.rounded.Close
import androidx.compose.material.icons.rounded.Computer
import androidx.compose.material.icons.rounded.Dns
import androidx.compose.material.icons.rounded.Extension
import androidx.compose.material.icons.rounded.Inventory2
import androidx.compose.material.icons.rounded.Language
import androidx.compose.material.icons.rounded.Link
import androidx.compose.material.icons.rounded.Memory
import androidx.compose.material.icons.rounded.PhoneIphone
import androidx.compose.material.icons.rounded.Remove
import androidx.compose.material.icons.rounded.Storage
import androidx.compose.material.icons.rounded.Widgets
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.hapticfeedback.HapticFeedbackType
import androidx.compose.ui.platform.LocalHapticFeedback
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import com.stellartechstudio.stellarone.R
import com.stellartechstudio.stellarone.data.AppViewModel
import com.stellartechstudio.stellarone.data.CustomFeature
import com.stellartechstudio.stellarone.data.FeatureEstimate
import com.stellartechstudio.stellarone.data.FeatureGroup
import com.stellartechstudio.stellarone.ui.components.AppCard
import com.stellartechstudio.stellarone.ui.components.CircleIconButton
import com.stellartechstudio.stellarone.ui.components.DetailScaffold
import com.stellartechstudio.stellarone.ui.components.Format
import com.stellartechstudio.stellarone.ui.components.IconCircle
import com.stellartechstudio.stellarone.ui.components.PrimaryButton
import com.stellartechstudio.stellarone.ui.components.SecondaryButton
import com.stellartechstudio.stellarone.ui.theme.Dimens

/** Material icon for a price-list group (iOS uses the SF Symbol stored on the group). */
fun groupIcon(code: String): ImageVector = when (code) {
    "web" -> Icons.Rounded.Language
    "web-addon" -> Icons.Rounded.Extension
    "system" -> Icons.Rounded.Dns
    "app" -> Icons.Rounded.PhoneIphone
    "app-addon" -> Icons.Rounded.Widgets
    "desktop" -> Icons.Rounded.Computer
    "ai" -> Icons.Rounded.AutoAwesome
    "openclaw" -> Icons.Rounded.Memory
    "saas" -> Icons.Rounded.Cloud
    "design" -> Icons.Rounded.Brush
    "marketing" -> Icons.Rounded.Campaign
    "cloud" -> Icons.Rounded.Storage
    "care" -> Icons.Rounded.Build
    "integration" -> Icons.Rounded.Link
    "consulting" -> Icons.AutoMirrored.Rounded.Chat
    else -> Icons.Rounded.Inventory2
}

/** "RM 888 起" / "From RM 150 / page". */
@Composable
fun priceLabel(feature: CustomFeature): String {
    val amount = Format.sen(feature.priceSen)
    val withUnit = feature.unit.suffix?.let { stringResource(it, amount) } ?: amount
    return if (feature.isFrom) stringResource(R.string.price_from, withUnit) else withUnit
}

/** Two-column grid of price-list categories on the Custom page. */
@Composable
fun FeatureGroupGrid(vm: AppViewModel, onOpen: (FeatureGroup) -> Unit) {
    Column(verticalArrangement = Arrangement.spacedBy(12.dp)) {
        vm.featureGroups.chunked(2).forEach { row ->
            Row(horizontalArrangement = Arrangement.spacedBy(12.dp), modifier = Modifier.height(androidx.compose.foundation.layout.IntrinsicSize.Min)) {
                row.forEach { group ->
                    val inGroup = vm.features.filter { it.groupCode == group.code }
                    val picked = inGroup.count { it.code in vm.featureSelection }
                    GroupTile(group, inGroup.size, picked, Modifier.weight(1f).fillMaxHeight()) { onOpen(group) }
                }
                if (row.size == 1) Spacer(Modifier.weight(1f))
            }
        }
    }
}

@Composable
private fun GroupTile(group: FeatureGroup, count: Int, picked: Int, modifier: Modifier, onClick: () -> Unit) {
    val scheme = MaterialTheme.colorScheme
    val active = picked > 0
    val container by animateColorAsState(if (active) scheme.primary else scheme.surfaceContainer, label = "group")
    val content = if (active) scheme.onPrimary else scheme.onSurface
    Row(
        modifier
            .clip(RoundedCornerShape(Dimens.cardRadius))
            .background(container)
            .clickable(onClick = onClick)
            .heightIn(min = 76.dp)
            .padding(horizontal = 12.dp, vertical = 12.dp),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        IconCircle(
            groupIcon(group.code),
            size = 36.dp,
            container = if (active) scheme.onPrimary.copy(alpha = 0.15f) else scheme.background,
            tint = content,
        )
        Spacer(Modifier.width(10.dp))
        Column(verticalArrangement = Arrangement.spacedBy(2.dp)) {
            Text(group.name.current, style = MaterialTheme.typography.labelLarge, color = content, maxLines = 3, overflow = TextOverflow.Ellipsis)
            Text(
                if (active) stringResource(R.string.custom_group_selected, picked) else stringResource(R.string.custom_group_count, count),
                style = MaterialTheme.typography.labelSmall,
                color = content.copy(alpha = 0.7f),
            )
        }
    }
}

/** The customer's pick with quantities and reference totals. */
@Composable
fun SelectedFeaturesCard(vm: AppViewModel) {
    val picked = vm.selectedFeatures
    if (picked.isEmpty()) return
    AppCard {
        Column(verticalArrangement = Arrangement.spacedBy(14.dp)) {
            Text(stringResource(R.string.custom_selected_count, picked.size), style = MaterialTheme.typography.titleSmall)
            picked.forEach { feature ->
                Row(verticalAlignment = Alignment.CenterVertically) {
                    Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(2.dp)) {
                        Text(feature.name.current, style = MaterialTheme.typography.bodyMedium, maxLines = 2, overflow = TextOverflow.Ellipsis)
                        Text(priceLabel(feature), style = MaterialTheme.typography.labelSmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
                    }
                    if (feature.unit.countable) {
                        QtyStepper(vm.featureSelection[feature.code] ?: 1) { vm.setFeatureQty(feature.code, it) }
                        Spacer(Modifier.width(8.dp))
                    }
                    CircleIconButton(Icons.Rounded.Close, stringResource(R.string.custom_remove), { vm.toggleFeature(feature.code) }, size = 32.dp)
                }
            }
            EstimateLines(vm.featureEstimate)
            Text(stringResource(R.string.custom_est_note), style = MaterialTheme.typography.labelSmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
        }
    }
}

@Composable
private fun EstimateLines(estimate: FeatureEstimate) {
    val lines = listOfNotNull(
        estimate.onceSen.takeIf { it > 0 }?.let { R.string.custom_est_once to it },
        estimate.monthlySen.takeIf { it > 0 }?.let { R.string.custom_est_monthly to it },
        estimate.yearlySen.takeIf { it > 0 }?.let { R.string.custom_est_yearly to it },
    )
    Column(
        Modifier.fillMaxWidth().clip(RoundedCornerShape(14.dp)).background(MaterialTheme.colorScheme.background).padding(14.dp),
        verticalArrangement = Arrangement.spacedBy(6.dp),
    ) {
        lines.forEach { (label, sen) ->
            Row(verticalAlignment = Alignment.CenterVertically) {
                Text(stringResource(label), style = MaterialTheme.typography.bodyMedium, modifier = Modifier.weight(1f))
                Text(stringResource(R.string.price_from, Format.sen(sen)), style = MaterialTheme.typography.titleSmall, fontWeight = FontWeight.SemiBold)
            }
        }
    }
}

@Composable
private fun QtyStepper(value: Int, onChange: (Int) -> Unit) {
    Row(
        Modifier.clip(CircleShape).background(MaterialTheme.colorScheme.surfaceContainerHighest).padding(2.dp),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        StepButton(Icons.Rounded.Remove, enabled = value > 1) { onChange(value - 1) }
        Text("$value", style = MaterialTheme.typography.labelLarge, modifier = Modifier.padding(horizontal = 6.dp))
        StepButton(Icons.Rounded.Add, enabled = value < 999) { onChange(value + 1) }
    }
}

@Composable
private fun StepButton(icon: ImageVector, enabled: Boolean, onClick: () -> Unit) {
    Box(
        Modifier.size(28.dp).clip(CircleShape).clickable(enabled = enabled, onClick = onClick),
        contentAlignment = Alignment.Center,
    ) {
        Icon(
            icon,
            stringResource(R.string.custom_quantity),
            Modifier.size(16.dp),
            tint = MaterialTheme.colorScheme.onSurface.copy(alpha = if (enabled) 1f else 0.3f),
        )
    }
}

/** One price-list category: tap a card for the full description, tap the circle to add or remove. */
@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun FeatureGroupScreen(vm: AppViewModel, code: String, onOpen: (String) -> Unit, onBack: () -> Unit) {
    val group = vm.featureGroups.firstOrNull { it.code == code }
    val list = vm.features.filter { it.groupCode == code }
    val haptics = LocalHapticFeedback.current

    DetailScaffold(
        title = group?.name?.current.orEmpty(),
        onBack = onBack,
        bottomBar = {
            if (vm.featureSelection.isNotEmpty()) {
                Box(Modifier.fillMaxWidth().background(MaterialTheme.colorScheme.background).navigationBarsPadding().padding(horizontal = Dimens.screenPadding, vertical = 12.dp)) {
                    PrimaryButton(stringResource(R.string.custom_done_selected, vm.featureSelection.size), onBack, Modifier.fillMaxWidth())
                }
            }
        },
    ) { padding ->
        LazyColumn(
            contentPadding = PaddingValues(
                start = Dimens.screenPadding,
                end = Dimens.screenPadding,
                top = padding.calculateTopPadding() + 8.dp,
                bottom = padding.calculateBottomPadding() + 24.dp,
            ),
            verticalArrangement = Arrangement.spacedBy(12.dp),
        ) {
            items(list, key = { it.code }) { feature ->
                FeatureRow(feature, feature.code in vm.featureSelection, onOpen = { onOpen(feature.code) }) {
                    vm.toggleFeature(feature.code)
                    haptics.performHapticFeedback(HapticFeedbackType.TextHandleMove)
                }
            }
        }
    }
}

@Composable
private fun FeatureRow(feature: CustomFeature, selected: Boolean, onOpen: () -> Unit, onToggle: () -> Unit) {
    Row(
        Modifier
            .fillMaxWidth()
            .clip(RoundedCornerShape(Dimens.cardRadius))
            .background(MaterialTheme.colorScheme.surfaceContainer)
            .clickable(onClick = onOpen)
            .padding(start = 18.dp, top = 16.dp, bottom = 16.dp, end = 12.dp),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(4.dp)) {
            Text(feature.name.current, style = MaterialTheme.typography.titleSmall)
            Text(priceLabel(feature), style = MaterialTheme.typography.labelLarge, fontWeight = FontWeight.SemiBold)
            Text(
                feature.description.current,
                style = MaterialTheme.typography.bodySmall,
                color = MaterialTheme.colorScheme.onSurfaceVariant,
                maxLines = 2,
                overflow = TextOverflow.Ellipsis,
            )
        }
        Spacer(Modifier.width(12.dp))
        CircleIconButton(
            if (selected) Icons.Rounded.Check else Icons.Rounded.Add,
            stringResource(if (selected) R.string.custom_remove else R.string.custom_add),
            onToggle,
            size = 40.dp,
            filled = selected,
        )
    }
}

/** Full page for one price-list item: description, price, quantity and add / remove. */
@Composable
fun FeatureDetailScreen(vm: AppViewModel, code: String, onBack: () -> Unit) {
    val feature = vm.features.firstOrNull { it.code == code }
    val selected = code in vm.featureSelection
    DetailScaffold(
        title = feature?.name?.current.orEmpty(),
        onBack = onBack,
        bottomBar = {
            if (feature != null) {
                Box(Modifier.fillMaxWidth().background(MaterialTheme.colorScheme.background).navigationBarsPadding().padding(horizontal = Dimens.screenPadding, vertical = 12.dp)) {
                    if (selected) {
                        SecondaryButton(stringResource(R.string.custom_remove), { vm.toggleFeature(code); onBack() }, Modifier.fillMaxWidth())
                    } else {
                        PrimaryButton(stringResource(R.string.custom_add), { vm.toggleFeature(code); onBack() }, Modifier.fillMaxWidth(), icon = Icons.Rounded.Add)
                    }
                }
            }
        },
    ) { padding ->
        if (feature == null) return@DetailScaffold
        Column(
            Modifier
                .fillMaxWidth()
                .padding(padding)
                .verticalScroll(rememberScrollState())
                .padding(horizontal = Dimens.screenPadding, vertical = 8.dp),
            verticalArrangement = Arrangement.spacedBy(16.dp),
        ) {
            Text(priceLabel(feature), style = MaterialTheme.typography.titleLarge, fontWeight = FontWeight.SemiBold)
            Text(feature.description.current, style = MaterialTheme.typography.bodyLarge, color = MaterialTheme.colorScheme.onSurfaceVariant)
            if (selected && feature.unit.countable) {
                Row(
                    Modifier
                        .fillMaxWidth()
                        .clip(RoundedCornerShape(Dimens.cardRadius))
                        .background(MaterialTheme.colorScheme.surfaceContainer)
                        .padding(16.dp),
                    verticalAlignment = Alignment.CenterVertically,
                ) {
                    Text(stringResource(R.string.custom_quantity), style = MaterialTheme.typography.bodyMedium, modifier = Modifier.weight(1f))
                    QtyStepper(vm.featureSelection[code] ?: 1) { vm.setFeatureQty(code, it) }
                }
            }
            Text(stringResource(R.string.custom_est_note), style = MaterialTheme.typography.labelSmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
        }
    }
}
