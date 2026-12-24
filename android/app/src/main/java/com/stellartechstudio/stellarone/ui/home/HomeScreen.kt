package com.stellartechstudio.stellarone.ui.home

import android.content.Intent
import androidx.compose.foundation.background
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
import androidx.compose.material.icons.automirrored.rounded.Chat
import androidx.compose.material.icons.automirrored.rounded.KeyboardArrowRight
import androidx.compose.material.icons.rounded.TrackChanges
import androidx.compose.material3.Badge
import androidx.compose.material3.BadgedBox
import androidx.compose.material3.FloatingActionButton
import com.stellartechstudio.stellarone.ui.projects.ProjectProgressCard
import androidx.compose.material3.ButtonDefaults
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.remember
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.unit.dp
import androidx.navigation.NavHostController
import com.stellartechstudio.stellarone.R
import com.stellartechstudio.stellarone.data.AdTarget
import com.stellartechstudio.stellarone.data.AdBanner
import com.stellartechstudio.stellarone.data.AppTab
import com.stellartechstudio.stellarone.data.Localized
import com.stellartechstudio.stellarone.data.AppViewModel
import com.stellartechstudio.stellarone.data.Links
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
    val context = LocalContext.current
    // Shown in the ad slot until marketing adds rows to so_banners.
    val adCustom = stringResource(R.string.home_ad_custom)
    val adShop = stringResource(R.string.home_ad_shop)
    val defaultBanners = remember(adCustom, adShop) {
        listOf(
            AdBanner("default-custom", Localized.same(adCustom), "", AdTarget.Tab(AppTab.CUSTOM)),
            AdBanner("default-shop", Localized.same(adShop), "", AdTarget.Tab(AppTab.SHOP)),
        )
    }
    TabScaffold(
        title = stringResource(R.string.tab_home),
        actions = {
            IconButton(onClick = { nav.navigate(Routes.NOTIFICATIONS) }) {
                BadgedBox(badge = { if (vm.unreadCount > 0) Badge { Text("${vm.unreadCount}") } }) {
                    Icon(Icons.Rounded.Notifications, stringResource(R.string.me_notifications))
                }
            }
        },
        // Customer service on WhatsApp: floating circle at the top-right edge of the bottom bar.
        floatingActionButton = {
            FloatingActionButton(
                onClick = { com.stellartechstudio.stellarone.ui.login.openUrl(context, Links.WHATSAPP) },
                shape = CircleShape,
                containerColor = MaterialTheme.colorScheme.primary,
                contentColor = MaterialTheme.colorScheme.onPrimary,
            ) {
                Icon(Icons.AutoMirrored.Rounded.Chat, stringResource(R.string.home_whatsapp))
            }
        },
    ) { padding ->
        LazyColumn(
            contentPadding = PaddingValues(
                start = Dimens.screenPadding,
                end = Dimens.screenPadding,
                top = padding.calculateTopPadding(),
                bottom = 96.dp,
            ),
            verticalArrangement = Arrangement.spacedBy(Dimens.sectionSpacing),
        ) {
            item {
                    AdCarousel(vm.banners.ifEmpty { defaultBanners }) { ad ->
                        when (val target = ad.target) {
                            is AdTarget.ProductPage -> if (vm.product(target.productId) != null) nav.navigate(Routes.product(target.productId))
                            is AdTarget.Tab -> vm.selectedTab = target.tab
                            is AdTarget.Link -> com.stellartechstudio.stellarone.ui.login.openUrl(context, target.url)
                            null -> Unit
                        }
                    }
            }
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
    item {
        Column(verticalArrangement = Arrangement.spacedBy(14.dp)) {
            SectionHeader(stringResource(R.string.home_my_project))
            val project = vm.visibleProjects.firstOrNull { it.status != ProjectStatus.COMPLETED }
            if (project != null) {
                ProjectProgressCard(project) { nav.navigate(Routes.project(project.id)) }
            } else {
                NoProjectCard { vm.selectedTab = AppTab.SHOP }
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

/** Placeholder in the progress-card slot before the customer has a project. */
@Composable
private fun NoProjectCard(onClick: () -> Unit) {
    Row(
        Modifier
            .fillMaxWidth()
            .clip(RoundedCornerShape(Dimens.cardRadius))
            .background(MaterialTheme.colorScheme.surfaceContainer)
            .clickable(onClick = onClick)
            .padding(18.dp),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(6.dp)) {
            Text(stringResource(R.string.home_no_project), style = MaterialTheme.typography.titleSmall)
            Text(stringResource(R.string.home_no_project_hint), style = MaterialTheme.typography.bodySmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
        }
        Icon(Icons.AutoMirrored.Rounded.KeyboardArrowRight, null, tint = MaterialTheme.colorScheme.onSurfaceVariant)
    }
}

// ---------------- Agent ----------------

private fun androidx.compose.foundation.lazy.LazyListScope.agentHome(vm: AppViewModel) {
    item {
        StatGrid(
            listOf(
                Triple(R.string.home_commission_month, Format.money(vm.commissionThisMonth), Icons.Rounded.Payments),
                Triple(R.string.home_active_clients, "${vm.agentCustomers.size}", Icons.Rounded.Groups),
                Triple(R.string.home_leads, "${vm.leads.size}", Icons.Rounded.TrackChanges),
                Triple(R.string.home_conversion, Format.percent(vm.leadConversion), Icons.AutoMirrored.Rounded.TrendingUp),
            ),
        )
    }
    item {
        val context = LocalContext.current
        val shareTitle = stringResource(R.string.home_share_catalog)
        Row(Modifier.fillMaxWidth()) {
            QuickAction(stringResource(R.string.home_new_lead), Icons.Rounded.PersonAdd, { vm.selectedTab = AppTab.CUSTOM }, Modifier.weight(1f))
            QuickAction(shareTitle, Icons.Rounded.Share, { shareText(context, shareTitle, Links.CATALOG) }, Modifier.weight(1f))
            QuickAction(stringResource(R.string.home_create_quote), Icons.AutoMirrored.Rounded.NoteAdd, { vm.selectedTab = AppTab.CUSTOM }, Modifier.weight(1f))
        }
    }
    if (vm.leads.isNotEmpty()) item {
        Column(verticalArrangement = Arrangement.spacedBy(14.dp)) {
            SectionHeader(stringResource(R.string.home_recent_leads))
            AppCard(padding = 12.dp) {
                val leads = vm.leads.take(5)
                leads.forEachIndexed { index, lead ->
                    Row(Modifier.fillMaxWidth().padding(vertical = 10.dp), verticalAlignment = Alignment.CenterVertically) {
                        Avatar(lead.name)
                        Column(Modifier.weight(1f).padding(horizontal = 12.dp)) {
                            Text(lead.name, style = MaterialTheme.typography.titleSmall)
                            Text(lead.company, style = MaterialTheme.typography.bodySmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
                        }
                        StatusBadge(stringResource(lead.temperature.title), lead.temperature.color())
                    }
                    if (index < leads.lastIndex) HorizontalDivider(Modifier.padding(start = 56.dp), color = MaterialTheme.colorScheme.outlineVariant)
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
                Triple(R.string.home_revenue, Format.compactMoney(vm.paidOrders.sumOf { it.amountPaidSen } / 100.0), Icons.Rounded.BarChart),
                Triple(R.string.home_orders, "${vm.paidOrders.size}", Icons.Rounded.ShoppingBag),
                Triple(R.string.home_active_projects, "${vm.projects.count { it.status != ProjectStatus.COMPLETED }}", Icons.Rounded.Layers),
                Triple(R.string.home_agents, "${vm.agentCount}", Icons.Rounded.Groups),
            ),
        )
    }
    item {
        Column(verticalArrangement = Arrangement.spacedBy(14.dp)) {
            SectionHeader(stringResource(R.string.home_revenue_trend))
            AppCard { RevenueChart(vm.revenueByMonth()) }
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
                            CircleIconButton(Icons.Rounded.Close, stringResource(R.string.common_reject), { vm.resolve(approval, approve = false) }, size = 36.dp)
                            Spacer(Modifier.width(8.dp))
                            CircleIconButton(Icons.Rounded.Check, stringResource(R.string.common_approve), { vm.resolve(approval, approve = true) }, size = 36.dp, filled = true)
                        }
                        if (index < vm.approvals.lastIndex) HorizontalDivider(Modifier.padding(start = 56.dp), color = MaterialTheme.colorScheme.outlineVariant)
                    }
                }
            }
        }
    }
    val activities = vm.activities
    if (activities.isNotEmpty()) item {
        Column(verticalArrangement = Arrangement.spacedBy(14.dp)) {
            SectionHeader(stringResource(R.string.home_activity))
            AppCard(padding = 12.dp) {
                activities.forEach { activity ->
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
private fun RevenueChart(revenue: List<com.stellartechstudio.stellarone.data.RevenuePoint>) {
    val max = revenue.maxOf { it.amount }.coerceAtLeast(1.0)
    val monthFormat = java.time.format.DateTimeFormatter.ofPattern("MMM", java.util.Locale.getDefault())
    Row(
        Modifier.fillMaxWidth().height(160.dp),
        horizontalArrangement = Arrangement.spacedBy(10.dp),
        verticalAlignment = Alignment.Bottom,
    ) {
        revenue.forEachIndexed { index, point ->
            val latest = index == revenue.lastIndex
            Column(Modifier.weight(1f).fillMaxHeight(), horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.Bottom) {
                Box(
                    Modifier
                        .fillMaxWidth()
                        .fillMaxHeight(((point.amount / max).toFloat() * 0.82f).coerceAtLeast(0.02f))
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
