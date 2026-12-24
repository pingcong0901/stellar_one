package com.stellartechstudio.stellarone.ui.custom

import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.ui.text.input.KeyboardType
import androidx.compose.foundation.layout.size
import androidx.compose.material3.Icon
import androidx.compose.foundation.shape.CircleShape
import com.stellartechstudio.stellarone.ui.components.SegmentedBar
import com.stellartechstudio.stellarone.ui.components.SegmentedFilter
import androidx.compose.animation.animateColorAsState
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.LazyListScope
import androidx.compose.foundation.lazy.LazyRow
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.Check
import androidx.compose.material.icons.rounded.Close
import androidx.compose.material.icons.rounded.Inbox
import androidx.navigation.NavHostController
import com.stellartechstudio.stellarone.ui.Routes
import com.stellartechstudio.stellarone.ui.components.DetailScaffold
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.material3.TextField
import androidx.compose.material3.TextFieldDefaults
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.hapticfeedback.HapticFeedbackType
import androidx.compose.ui.platform.LocalFocusManager
import androidx.compose.ui.platform.LocalHapticFeedback
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.unit.dp
import com.stellartechstudio.stellarone.R
import com.stellartechstudio.stellarone.data.AppViewModel
import com.stellartechstudio.stellarone.data.CustomRequest
import kotlinx.coroutines.launch
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.remember
import com.stellartechstudio.stellarone.data.RequestStatus
import com.stellartechstudio.stellarone.data.Role
import com.stellartechstudio.stellarone.data.Timeline
import com.stellartechstudio.stellarone.data.FeatureGroup
import com.stellartechstudio.stellarone.ui.components.AppCard
import com.stellartechstudio.stellarone.ui.components.Chip
import com.stellartechstudio.stellarone.ui.components.CircleIconButton
import com.stellartechstudio.stellarone.ui.components.Format
import com.stellartechstudio.stellarone.ui.components.IconCircle
import com.stellartechstudio.stellarone.ui.components.PrimaryButton
import com.stellartechstudio.stellarone.ui.components.SecondaryButton
import com.stellartechstudio.stellarone.ui.components.SectionHeader
import com.stellartechstudio.stellarone.ui.components.StatusBadge
import com.stellartechstudio.stellarone.ui.components.TabScaffold
import com.stellartechstudio.stellarone.ui.components.color
import com.stellartechstudio.stellarone.ui.login.CapsuleField
import com.stellartechstudio.stellarone.ui.theme.Dimens

@Composable
fun CustomScreen(vm: AppViewModel, nav: NavHostController) {
    var filter by rememberSaveable { mutableStateOf<RequestStatus?>(null) }
    val isAdmin = vm.currentRole == Role.ADMIN

    TabScaffold(
        title = stringResource(if (isAdmin) R.string.custom_inbox else R.string.tab_custom),
        actions = {
            if (!isAdmin) {
                CircleIconButton(
                    Icons.Rounded.Inbox,
                    stringResource(requestListTitle(vm.currentRole)),
                    { nav.navigate(Routes.REQUESTS) },
                    size = 40.dp,
                    modifier = Modifier.padding(end = 8.dp),
                )
            }
        },
    ) { padding ->
        LazyColumn(
            contentPadding = PaddingValues(
                start = Dimens.screenPadding,
                end = Dimens.screenPadding,
                top = padding.calculateTopPadding(),
                bottom = 32.dp,
            ),
            verticalArrangement = Arrangement.spacedBy(16.dp),
        ) {
            when (vm.currentRole) {
                Role.CUSTOMER, Role.AGENT -> {
                    item { RequestForm(vm, forAgent = vm.currentRole == Role.AGENT) { nav.navigate(Routes.featureGroup(it.code)) } }
                }
                Role.ADMIN -> {
                    item {
                        SegmentedFilter(RequestStatus.entries, filter, { filter = it }) { stringResource(it.title) }
                    }
                    requestItems(vm, vm.requests.filter { filter == null || it.status == filter }, admin = true)
                }
            }
        }
    }
}

private fun requestListTitle(role: Role) =
    if (role == Role.AGENT) R.string.custom_client_requests else R.string.custom_my_requests

/** "My requests" / "Client requests", opened from the top-right circle button. */
@Composable
fun RequestsScreen(vm: AppViewModel, onBack: () -> Unit) {
    DetailScaffold(title = stringResource(requestListTitle(vm.currentRole)), onBack = onBack) { padding ->
        LazyColumn(
            contentPadding = PaddingValues(
                start = Dimens.screenPadding,
                end = Dimens.screenPadding,
                top = padding.calculateTopPadding() + 8.dp,
                bottom = 32.dp,
            ),
            verticalArrangement = Arrangement.spacedBy(16.dp),
        ) {
            requestItems(vm, vm.visibleRequests, admin = false)
        }
    }
}

private fun LazyListScope.requestItems(vm: AppViewModel, list: List<CustomRequest>, admin: Boolean) {
    if (list.isEmpty()) {
        item {
            AppCard {
                Text(
                    stringResource(R.string.custom_empty),
                    color = MaterialTheme.colorScheme.onSurfaceVariant,
                    modifier = Modifier.fillMaxWidth(),
                    textAlign = androidx.compose.ui.text.style.TextAlign.Center,
                )
            }
        }
    }
    items(list, key = { it.id }) { request -> RequestCard(vm, request, admin) }
}

@Composable
private fun RequestForm(vm: AppViewModel, forAgent: Boolean, onOpenGroup: (FeatureGroup) -> Unit) {
    var timeline by rememberSaveable { mutableStateOf(Timeline.THREE_MONTHS) }
    var budgetMin by rememberSaveable { mutableStateOf("") }
    var budgetMax by rememberSaveable { mutableStateOf("") }
    val minRM = budgetMin.toLongOrNull()
    val maxRM = budgetMax.toLongOrNull()
    val budgetValid = minRM == null || maxRM == null || minRM <= maxRM
    var client by rememberSaveable { mutableStateOf("") }
    var details by rememberSaveable { mutableStateOf("") }
    var submitted by rememberSaveable { mutableStateOf(false) }
    val focus = LocalFocusManager.current
    val haptics = LocalHapticFeedback.current
    val scope = rememberCoroutineScope()
    var sending by remember { mutableStateOf(false) }
    var failed by remember { mutableStateOf(false) }
    val canSubmit = !sending && budgetValid && (vm.featureSelection.isNotEmpty() || details.isNotBlank()) && (!forAgent || client.isNotBlank())

    Column(verticalArrangement = Arrangement.spacedBy(24.dp)) {
        Field(stringResource(R.string.custom_pick)) {
            Text(stringResource(R.string.custom_pick_hint), style = MaterialTheme.typography.bodySmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
            FeatureGroupGrid(vm, onOpenGroup)
        }

        SelectedFeaturesCard(vm)

        Field(stringResource(R.string.custom_budget)) {
            Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(10.dp)) {
                CapsuleField(
                    budgetMin,
                    { budgetMin = it.filter(Char::isDigit).take(9) },
                    "RM · " + stringResource(R.string.custom_budget_min),
                    modifier = Modifier.weight(1f),
                    keyboardOptions = KeyboardOptions(keyboardType = KeyboardType.Number),
                )
                Text("–", color = MaterialTheme.colorScheme.onSurfaceVariant)
                CapsuleField(
                    budgetMax,
                    { budgetMax = it.filter(Char::isDigit).take(9) },
                    "RM · " + stringResource(R.string.custom_budget_max),
                    modifier = Modifier.weight(1f),
                    keyboardOptions = KeyboardOptions(keyboardType = KeyboardType.Number),
                )
            }
            if (!budgetValid) {
                Text(stringResource(R.string.custom_budget_invalid), style = MaterialTheme.typography.bodySmall, color = MaterialTheme.colorScheme.error)
            }
        }

        Field(stringResource(R.string.custom_timeline)) {
            SegmentedBar(Timeline.entries, timeline, { timeline = it }) { stringResource(it.title) }
        }

        if (forAgent) {
            // Agents submit for a customer assigned to them (RLS checks so_agent_customers).
            Field(stringResource(R.string.custom_client)) {
                if (vm.agentCustomers.isEmpty()) {
                    Text("—", color = MaterialTheme.colorScheme.onSurfaceVariant)
                } else {
                    LazyRow(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                        items(vm.agentCustomers) { id ->
                            Chip(vm.customerNames[id] ?: customerLabel(id), client == id, { client = id })
                        }
                    }
                }
            }
        }

        Field(stringResource(R.string.custom_notes)) {
            TextField(
                value = details,
                onValueChange = { details = it },
                placeholder = { Text(stringResource(R.string.custom_notes_placeholder)) },
                minLines = 4,
                maxLines = 8,
                shape = RoundedCornerShape(Dimens.cardRadius),
                colors = TextFieldDefaults.colors(
                    focusedContainerColor = MaterialTheme.colorScheme.surfaceContainer,
                    unfocusedContainerColor = MaterialTheme.colorScheme.surfaceContainer,
                    focusedIndicatorColor = Color.Transparent,
                    unfocusedIndicatorColor = Color.Transparent,
                ),
                modifier = Modifier.fillMaxWidth().heightIn(min = 120.dp),
            )
        }

        PrimaryButton(
            stringResource(R.string.custom_submit),
            enabled = canSubmit,
            onClick = {
                focus.clearFocus()
                sending = true
                failed = false
                scope.launch {
                    val ok = vm.submitRequest(timeline, details, if (forAgent) client else null, minRM, maxRM)
                    sending = false
                    if (ok) {
                        details = ""
                        client = ""
                        budgetMin = ""
                        budgetMax = ""
                        submitted = true
                        haptics.performHapticFeedback(HapticFeedbackType.LongPress)
                    } else {
                        failed = true
                    }
                }
            },
            modifier = Modifier.fillMaxWidth(),
        )
        if (failed) Text(stringResource(R.string.common_error), color = MaterialTheme.colorScheme.error, style = MaterialTheme.typography.bodySmall)
    }

    if (submitted) {
        AlertDialog(
            onDismissRequest = { submitted = false },
            confirmButton = { TextButton(onClick = { submitted = false }) { Text(stringResource(R.string.common_done)) } },
            title = { Text(stringResource(R.string.custom_submitted)) },
            text = { Text(stringResource(R.string.custom_sub)) },
            containerColor = MaterialTheme.colorScheme.background,
        )
    }
}

@Composable
private fun Field(title: String, content: @Composable () -> Unit) {
    Column(verticalArrangement = Arrangement.spacedBy(10.dp)) {
        Text(title, style = MaterialTheme.typography.labelLarge, color = MaterialTheme.colorScheme.onSurfaceVariant)
        content()
    }
}

@Composable
private fun RequestCard(vm: AppViewModel, request: CustomRequest, admin: Boolean) {
    AppCard {
        Row(verticalAlignment = Alignment.Top) {
            IconCircle(request.type.icon)
            Column(Modifier.weight(1f).padding(horizontal = 12.dp), verticalArrangement = Arrangement.spacedBy(3.dp)) {
                Text(request.title, style = MaterialTheme.typography.titleSmall)
                Text(listOfNotNull(request.client, request.budget.ifBlank { null }).joinToString(" · "), style = MaterialTheme.typography.bodySmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
                if (request.items.isNotEmpty()) {
                    val names = request.items.take(3).joinToString(" · ") { item -> item.name.current + if (item.qty > 1) " ×${item.qty}" else "" }
                    val more = request.items.size - 3
                    Text(
                        if (more > 0) names + " " + stringResource(R.string.custom_items_more, more) else names,
                        style = MaterialTheme.typography.bodySmall,
                        maxLines = 2,
                        overflow = androidx.compose.ui.text.style.TextOverflow.Ellipsis,
                    )
                }
                Text(Format.date(request.date), style = MaterialTheme.typography.labelSmall, color = MaterialTheme.colorScheme.onSurfaceVariant.copy(alpha = 0.7f))
            }
            StatusBadge(stringResource(request.status.title), request.status.color())
        }
        if (admin) {
            when (request.status) {
                RequestStatus.NEW -> {
                    Spacer(Modifier.padding(top = 14.dp))
                    SecondaryButton(stringResource(R.string.custom_quote), { vm.setStatus(request, RequestStatus.QUOTING) }, compact = true)
                }
                RequestStatus.QUOTING -> {
                    Row(Modifier.fillMaxWidth().padding(top = 14.dp), horizontalArrangement = Arrangement.End) {
                        CircleIconButton(Icons.Rounded.Close, stringResource(R.string.common_reject), { vm.setStatus(request, RequestStatus.REJECTED) }, size = 40.dp)
                        Spacer(Modifier.width(10.dp))
                        CircleIconButton(Icons.Rounded.Check, stringResource(R.string.common_approve), { vm.setStatus(request, RequestStatus.APPROVED) }, size = 40.dp, filled = true)
                    }
                }
                else -> Unit
            }
        }
    }
}

/** Fallback label for an assigned customer whose profile has no name yet. */
fun customerLabel(id: String) = "#" + id.take(8).uppercase()
