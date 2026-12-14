package com.stellartechstudio.stellarone.ui.home

import android.content.Intent
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.LazyRow
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.rounded.ArrowForward
import androidx.compose.material.icons.automirrored.rounded.NoteAdd
import androidx.compose.material.icons.automirrored.rounded.TrendingUp
import androidx.compose.material.icons.rounded.AutoAwesome
import androidx.compose.material.icons.rounded.BarChart
import androidx.compose.material.icons.rounded.Check
import androidx.compose.material.icons.rounded.Close
import androidx.compose.material.icons.rounded.Groups
import androidx.compose.material.icons.rounded.Layers
import androidx.compose.material.icons.rounded.Notifications
import androidx.compose.material.icons.rounded.Payments
import androidx.compose.material.icons.rounded.PersonAdd
import androidx.compose.material.icons.rounded.PieChart
import androidx.compose.material.icons.rounded.Add
import androidx.compose.material.icons.rounded.Share
import androidx.compose.material.icons.rounded.ShoppingBag
import androidx.compose.material.icons.rounded.SupportAgent
import androidx.compose.material.icons.rounded.TrackChanges
import androidx.compose.material3.Button
import androidx.compose.material3.ButtonDefaults
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.unit.dp
import androidx.navigation.NavHostController
import com.stellartechstudio.stellarone.R
import com.stellartechstudio.stellarone.data.AppTab
import com.stellartechstudio.stellarone.data.AppViewModel
import com.stellartechstudio.stellarone.data.MockData
import com.stellartechstudio.stellarone.data.Project
import com.stellartechstudio.stellarone.data.ProjectStatus
import com.stellartechstudio.stellarone.data.Role
import com.stellartechstudio.stellarone.ui.Routes
import com.stellartechstudio.stellarone.ui.components.AppCard
import com.stellartechstudio.stellarone.ui.components.Avatar
import com.stellartechstudio.stellarone.ui.components.CircleIconButton
import com.stellartechstudio.stellarone.ui.components.Format
import com.stellartechstudio.stellarone.ui.components.IconCircle
import com.stellartechstudio.stellarone.ui.components.ProgressBar
import com.stellartechstudio.stellarone.ui.components.QuickAction
import com.stellartechstudio.stellarone.ui.components.SectionHeader
import com.stellartechstudio.stellarone.ui.components.StatTile
import com.stellartechstudio.stellarone.ui.components.StatusBadge
import com.stellartechstudio.stellarone.ui.components.TabScaffold
import com.stellartechstudio.stellarone.ui.components.color
import com.stellartechstudio.stellarone.ui.shop.ProductCard
import com.stellartechstudio.stellarone.ui.theme.Dimens
import com.stellartechstudio.stellarone.ui.theme.LocalStatusColors

@Composable
fun HomeScreen(vm: AppViewModel, nav: NavHostController) {
    TabScaffold(
        title = stringResource(
            R.string.home_greeting,
            if (vm.currentRole == Role.ADMIN) stringResource(R.string.role_admin) else vm.firstName,
        ),
        actions = {
            IconButton(onClick = { vm.selectedTab = AppTab.ME }) {
                Icon(Icons.Rounded.Notifications, stringResource(R.string.me_notifications))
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
            verticalArrangement = Arrangement.spacedBy(Dimens.sectionSpacing),
        ) {
            when (vm.currentRole) {
                Role.CUSTOMER -> customerHome(vm, nav)
                Role.AGENT -> agentHome(vm)
                Role.ADMIN -> adminHome(vm)
            }
        }
    }
}

// ---------------- Customer ----------------

private fun androidx.compose.foundation.lazy.LazyListScope.customerHome(vm: AppViewModel, nav: NavHostController) {
    item { HeroCard { vm.selectedTab = AppTab.CUSTOM } }
    item {
        Row(Modifier.fillMaxWidth()) {
            QuickAction(stringResource(R.string.tab_shop), Icons.Rounded.ShoppingBag, { vm.selectedTab = AppTab.SHOP }, Modifier.weight(1f))
            QuickAction(stringResource(R.string.tab_custom), Icons.Rounded.AutoAwesome, { vm.selectedTab = AppTab.CUSTOM }, Modifier.weight(1f))
            QuickAction(stringResource(R.string.tab_projects), Icons.Rounded.Layers, { vm.selectedTab = AppTab.PROJECTS }, Modifier.weight(1f))
            QuickAction(stringResource(R.string.home_support), Icons.Rounded.SupportAgent, { vm.selectedTab = AppTab.ME }, Modifier.weight(1f))
        }
    }
    vm.visibleProjects.firstOrNull { it.status != ProjectStatus.COMPLETED }?.let { project ->
        item {
            Column(verticalArrangement = Arrangement.spacedBy(14.dp)) {
                SectionHeader(stringResource(R.string.home_my_project))
                ProjectSummaryCard(project, vm.currentRole) { nav.navigate(Routes.project(project.id)) }
            }
        }
    }
    item {
        Column(verticalArrangement = Arrangement.spacedBy(14.dp)) {
            SectionHeader(stringResource(R.string.home_featured), action = stringResource(R.string.home_see_all), onAction = { vm.selectedTab = AppTab.SHOP })
            LazyRow(horizontalArrangement = Arrangement.spacedBy(12.dp)) {
                items(vm.products.take(4), key = { it.id }) { product ->
                    ProductCard(product, vm.currentRole, Modifier.width(180.dp)) { nav.navigate(Routes.product(product.id)) }
                }
            }
        }
    }
}

@Composable
private fun HeroCard(onClick: () -> Unit) {
    val scheme = MaterialTheme.colorScheme
    Column(
        Modifier
            .fillMaxWidth()
            .clip(RoundedCornerShape(28.dp))
            .background(scheme.primary)
            .padding(24.dp),
        verticalArrangement = Arrangement.spacedBy(18.dp),
    ) {
        Icon(Icons.Rounded.AutoAwesome, null, tint = scheme.onPrimary)
        Column(verticalArrangement = Arrangement.spacedBy(6.dp)) {
            Text(stringResource(R.string.home_hero_title), style = MaterialTheme.typography.headlineMedium, color = scheme.onPrimary)
            Text(stringResource(R.string.home_hero_subtitle), style = MaterialTheme.typography.bodyMedium, color = scheme.onPrimary.copy(alpha = 0.7f))
        }
        Button(
            onClick = onClick,
            shape = CircleShape,
            colors = ButtonDefaults.buttonColors(containerColor = scheme.background, contentColor = scheme.onBackground),
            contentPadding = PaddingValues(horizontal = 20.dp),
            modifier = Modifier.height(44.dp),
        ) {
            Text(stringResource(R.string.home_hero_cta), style = MaterialTheme.typography.labelLarge)
            Spacer(Modifier.width(6.dp))
            Icon(Icons.AutoMirrored.Rounded.ArrowForward, null, Modifier.padding(0.dp))
        }
    }
}

// ---------------- Agent ----------------

private fun androidx.compose.foundation.lazy.LazyListScope.agentHome(vm: AppViewModel) {
    item {
        StatGrid(
            listOf(
                Triple(R.string.home_commission_month, Format.money(8420.0), Icons.Rounded.Payments),
                Triple(R.string.home_active_clients, "12", Icons.Rounded.Groups),
                Triple(R.string.home_leads, "28", Icons.Rounded.TrackChanges),
                Triple(R.string.home_conversion, Format.percent(0.32), Icons.AutoMirrored.Rounded.TrendingUp),
            ),
        )
    }
    item {
        val context = LocalContext.current
        val shareTitle = stringResource(R.string.home_share_catalog)
        Row(Modifier.fillMaxWidth()) {
            QuickAction(stringResource(R.string.home_new_lead), Icons.Rounded.PersonAdd, { vm.selectedTab = AppTab.CUSTOM }, Modifier.weight(1f))
            QuickAction(shareTitle, Icons.Rounded.Share, { shareText(context, shareTitle, MockData.CATALOG_URL) }, Modifier.weight(1f))
            QuickAction(stringResource(R.string.home_create_quote), Icons.AutoMirrored.Rounded.NoteAdd, { vm.selectedTab = AppTab.CUSTOM }, Modifier.weight(1f))
        }
    }
    item {
        Column(verticalArrangement = Arrangement.spacedBy(14.dp)) {
            SectionHeader(stringResource(R.string.home_recent_leads))
            AppCard(padding = 12.dp) {
                MockData.leads.forEachIndexed { index, lead ->
                    Row(Modifier.fillMaxWidth().padding(vertical = 10.dp), verticalAlignment = Alignment.CenterVertically) {
                        Avatar(lead.name)
                        Column(Modifier.weight(1f).padding(horizontal = 12.dp)) {
                            Text(lead.name, style = MaterialTheme.typography.titleSmall)
                            Text(lead.company, style = MaterialTheme.typography.bodySmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
                        }
                        Column(horizontalAlignment = Alignment.End, verticalArrangement = Arrangement.spacedBy(4.dp)) {
                            StatusBadge(stringResource(lead.temperature.title), lead.temperature.color())
                            Text(Format.money(lead.value), style = MaterialTheme.typography.bodySmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
                        }
                    }
                    if (index < MockData.leads.lastIndex) HorizontalDivider(Modifier.padding(start = 56.dp), color = MaterialTheme.colorScheme.outlineVariant)
                }
            }
        }
    }
}

fun shareText(context: android.content.Context, title: String, text: String) {
    val send = Intent(Intent.ACTION_SEND).apply {
        type = "text/plain"
        putExtra(Intent.EXTRA_TEXT, text)
    }
    context.startActivity(Intent.createChooser(send, title))
}

// ---------------- Admin ----------------

private fun androidx.compose.foundation.lazy.LazyListScope.adminHome(vm: AppViewModel) {
    item {
        StatGrid(
            listOf(
                Triple(R.string.home_revenue, Format.compactMoney(186_400.0), Icons.Rounded.BarChart),
                Triple(R.string.home_orders, "342", Icons.Rounded.ShoppingBag),
                Triple(R.string.home_active_projects, "${vm.projects.count { it.status != ProjectStatus.COMPLETED }}", Icons.Rounded.Layers),
                Triple(R.string.home_agents, "46", Icons.Rounded.Groups),
            ),
        )
    }
    item {
        Column(verticalArrangement = Arrangement.spacedBy(14.dp)) {
            SectionHeader(stringResource(R.string.home_revenue_trend))
            AppCard { RevenueChart() }
        }
    }
    item {
        Row(Modifier.fillMaxWidth()) {
            QuickAction(stringResource(R.string.home_add_product), Icons.Rounded.Add, { vm.selectedTab = AppTab.SHOP }, Modifier.weight(1f))
            QuickAction(stringResource(R.string.home_manage_users), Icons.Rounded.Groups, { vm.selectedTab = AppTab.ME }, Modifier.weight(1f))
            QuickAction(stringResource(R.string.home_reports), Icons.Rounded.PieChart, { vm.selectedTab = AppTab.ME }, Modifier.weight(1f))
        }
    }
    if (vm.approvals.isNotEmpty()) {
        item {
            Column(verticalArrangement = Arrangement.spacedBy(14.dp)) {
                SectionHeader(stringResource(R.string.home_pending))
                AppCard(padding = 12.dp) {
                    vm.approvals.forEachIndexed { index, approval ->
                        Row(Modifier.fillMaxWidth().padding(vertical = 8.dp), verticalAlignment = Alignment.CenterVertically) {
                            IconCircle(approval.kind.icon)
                            Column(Modifier.weight(1f).padding(horizontal = 12.dp)) {
                                Text(stringResource(approval.kind.title), style = MaterialTheme.typography.titleSmall)
                                Text(approval.subject, style = MaterialTheme.typography.bodySmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
                            }
                            CircleIconButton(Icons.Rounded.Close, stringResource(R.string.common_reject), { vm.resolve(approval) }, size = 36.dp)
                            Spacer(Modifier.width(8.dp))
                            CircleIconButton(Icons.Rounded.Check, stringResource(R.string.common_approve), { vm.resolve(approval) }, size = 36.dp, filled = true)
                        }
                        if (index < vm.approvals.lastIndex) HorizontalDivider(Modifier.padding(start = 56.dp), color = MaterialTheme.colorScheme.outlineVariant)
                    }
                }
            }
        }
    }
    item {
        Column(verticalArrangement = Arrangement.spacedBy(14.dp)) {
            SectionHeader(stringResource(R.string.home_activity))
            AppCard(padding = 12.dp) {
                MockData.activities.forEach { activity ->
                    Row(Modifier.fillMaxWidth().padding(vertical = 8.dp), verticalAlignment = Alignment.CenterVertically) {
                        IconCircle(activity.kind.icon)
                        Column(Modifier.padding(horizontal = 12.dp)) {
                            Text(stringResource(activity.kind.title, activity.argument), style = MaterialTheme.typography.bodyMedium)
                            Text(Format.relative(activity.time), style = MaterialTheme.typography.bodySmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
                        }
                    }
                }
            }
        }
    }
}

@Composable
private fun RevenueChart() {
    val max = MockData.revenue.maxOf { it.amount }
    val monthFormat = java.time.format.DateTimeFormatter.ofPattern("MMM", java.util.Locale.getDefault())
    Row(
        Modifier.fillMaxWidth().height(160.dp),
        horizontalArrangement = Arrangement.spacedBy(10.dp),
        verticalAlignment = Alignment.Bottom,
    ) {
        MockData.revenue.forEachIndexed { index, point ->
            val latest = index == MockData.revenue.lastIndex
            Column(Modifier.weight(1f).fillMaxHeight(), horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.Bottom) {
                Box(
                    Modifier
                        .fillMaxWidth()
                        .fillMaxHeight((point.amount / max).toFloat() * 0.82f)
                        .clip(RoundedCornerShape(8.dp))
                        .background(if (latest) MaterialTheme.colorScheme.primary else MaterialTheme.colorScheme.onSurfaceVariant.copy(alpha = 0.3f)),
                )
                Spacer(Modifier.height(6.dp))
                Text(point.month.format(monthFormat), style = MaterialTheme.typography.labelSmall, color = MaterialTheme.colorScheme.onSurfaceVariant, maxLines = 1)
            }
        }
    }
}

@Composable
private fun StatGrid(items: List<Triple<Int, String, androidx.compose.ui.graphics.vector.ImageVector>>) {
    Column(verticalArrangement = Arrangement.spacedBy(12.dp)) {
        items.chunked(2).forEach { row ->
            Row(horizontalArrangement = Arrangement.spacedBy(12.dp)) {
                row.forEach { (title, value, icon) ->
                    StatTile(stringResource(title), value, icon, Modifier.weight(1f))
                }
            }
        }
    }
}

// ---------------- Shared ----------------

@Composable
fun ProjectSummaryCard(project: Project, role: Role, onClick: () -> Unit) {
    val status = LocalStatusColors.current
    AppCard(onClick = onClick) {
        Row(verticalAlignment = Alignment.Top) {
            Column(Modifier.weight(1f)) {
                Text(project.name, style = MaterialTheme.typography.titleMedium)
                Text(
                    if (role == Role.CUSTOMER) project.manager else project.client,
                    style = MaterialTheme.typography.bodyMedium,
                    color = MaterialTheme.colorScheme.onSurfaceVariant,
                )
            }
            StatusBadge(stringResource(project.status.title), project.status.color())
        }
        Spacer(Modifier.height(14.dp))
        ProgressBar(project.progress)
        Spacer(Modifier.height(10.dp))
        Row {
            Text(stringResource(project.stage.title), style = MaterialTheme.typography.bodySmall, color = MaterialTheme.colorScheme.onSurfaceVariant, modifier = Modifier.weight(1f))
            Text(stringResource(R.string.projects_due, Format.date(project.due)), style = MaterialTheme.typography.bodySmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
        }
        if (role == Role.AGENT) {
            HorizontalDivider(Modifier.padding(vertical = 12.dp), color = MaterialTheme.colorScheme.outlineVariant)
            Row(verticalAlignment = Alignment.CenterVertically) {
                Text(stringResource(R.string.projects_commission), color = MaterialTheme.colorScheme.onSurfaceVariant, modifier = Modifier.weight(1f), style = MaterialTheme.typography.bodyMedium)
                Text(Format.money(project.commission), style = MaterialTheme.typography.titleSmall)
                Spacer(Modifier.width(8.dp))
                StatusBadge(
                    stringResource(if (project.commissionPaid) R.string.status_paid else R.string.status_pending),
                    if (project.commissionPaid) status.green else status.orange,
                )
            }
        }
    }
}
