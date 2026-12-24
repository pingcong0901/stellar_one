package com.stellartechstudio.stellarone.ui.me

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.grid.GridCells
import androidx.compose.foundation.lazy.grid.LazyVerticalGrid
import androidx.compose.foundation.lazy.grid.items
import androidx.compose.foundation.lazy.items
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.rounded.ReceiptLong
import androidx.compose.material.icons.rounded.AccountBalanceWallet
import androidx.compose.material.icons.rounded.CheckCircle
import androidx.compose.material.icons.rounded.HourglassTop
import androidx.compose.material.icons.rounded.Payments
import androidx.compose.material.icons.rounded.Verified
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.unit.dp
import androidx.navigation.NavHostController
import com.stellartechstudio.stellarone.R
import com.stellartechstudio.stellarone.data.AppViewModel
import com.stellartechstudio.stellarone.data.CommissionStatus
import com.stellartechstudio.stellarone.data.OrderStatus
import com.stellartechstudio.stellarone.ui.Routes
import com.stellartechstudio.stellarone.ui.components.AppCard
import com.stellartechstudio.stellarone.ui.components.DetailScaffold
import com.stellartechstudio.stellarone.ui.components.Format
import com.stellartechstudio.stellarone.ui.components.IconCircle
import com.stellartechstudio.stellarone.ui.theme.LocalStatusColors
import com.stellartechstudio.stellarone.ui.components.StatTile
import com.stellartechstudio.stellarone.ui.components.StatusBadge
import com.stellartechstudio.stellarone.ui.shop.ProductCard
import com.stellartechstudio.stellarone.ui.theme.Dimens
import java.time.ZoneId

/** Order history from so_orders (+ so_order_items). RLS: own orders; agents also see assigned customers'. */
@Composable
fun OrdersScreen(vm: AppViewModel, onBack: () -> Unit) {
    val status = LocalStatusColors.current
    DetailScaffold(title = stringResource(R.string.me_orders), onBack = onBack) { padding ->
        if (vm.orders.isEmpty()) {
            Empty(padding, R.string.orders_empty)
            return@DetailScaffold
        }
        LazyColumn(
            contentPadding = PaddingValues(Dimens.screenPadding, padding.calculateTopPadding() + 8.dp, Dimens.screenPadding, 32.dp),
            verticalArrangement = Arrangement.spacedBy(10.dp),
        ) {
            items(vm.orders, key = { it.id }) { order ->
                AppCard {
                    Row(verticalAlignment = Alignment.CenterVertically) {
                        Column(Modifier.weight(1f)) {
                            Text(order.orderNo, style = MaterialTheme.typography.titleSmall)
                            Text(Format.relative(order.createdAt), style = MaterialTheme.typography.labelSmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
                        }
                        val color = when (order.status) {
                            OrderStatus.PAID -> status.green
                            OrderStatus.PARTIALLY_PAID, OrderStatus.PENDING_PAYMENT -> status.orange
                            else -> MaterialTheme.colorScheme.onSurfaceVariant
                        }
                        StatusBadge(stringResource(order.status.title), color)
                    }
                    Spacer(Modifier.padding(top = 10.dp))
                    order.items.forEach { item ->
                        Row(Modifier.fillMaxWidth().padding(vertical = 2.dp)) {
                            Text("${item.names.current} × ${item.quantity}", style = MaterialTheme.typography.bodyMedium, modifier = Modifier.weight(1f))
                            Text(Format.sen(item.unitPriceSen * item.quantity), style = MaterialTheme.typography.bodyMedium)
                        }
                    }
                    HorizontalDivider(Modifier.padding(vertical = 10.dp), color = MaterialTheme.colorScheme.outlineVariant)
                    Text(stringResource(R.string.order_contract, Format.sen(order.contractTotalSen)), style = MaterialTheme.typography.bodySmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
                    if (order.amountDueSen != order.contractTotalSen) {
                        Text(stringResource(R.string.shop_due_now) + " " + Format.sen(order.amountDueSen), style = MaterialTheme.typography.bodySmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
                    }
                    if (order.amountPaidSen > 0) {
                        Text(stringResource(R.string.order_paid, Format.sen(order.amountPaidSen)), style = MaterialTheme.typography.titleSmall)
                    }
                }
            }
        }
    }
}

/** Invoices issued by the webhook after payment (so_invoices). */
@Composable
fun InvoicesScreen(vm: AppViewModel, onOpen: (String) -> Unit, onBack: () -> Unit) {
    val orderNo = vm.orders.associate { it.id to it.orderNo }
    DetailScaffold(title = stringResource(R.string.me_invoices), onBack = onBack) { padding ->
        if (vm.invoices.isEmpty()) {
            Empty(padding, R.string.invoices_empty)
            return@DetailScaffold
        }
        LazyColumn(
            contentPadding = PaddingValues(Dimens.screenPadding, padding.calculateTopPadding() + 8.dp, Dimens.screenPadding, 32.dp),
            verticalArrangement = Arrangement.spacedBy(10.dp),
        ) {
            items(vm.invoices, key = { it.id }) { invoice ->
                AppCard(onClick = { onOpen(invoice.id) }) {
                    Row(verticalAlignment = Alignment.CenterVertically) {
                        IconCircle(Icons.AutoMirrored.Rounded.ReceiptLong, size = 40.dp)
                        Column(Modifier.weight(1f).padding(horizontal = 12.dp)) {
                            Text(invoice.invoiceNo, style = MaterialTheme.typography.titleSmall)
                            Text(
                                listOfNotNull(orderNo[invoice.orderId], Format.date(invoice.issuedAt.atZone(ZoneId.systemDefault()).toLocalDate())).joinToString(" · "),
                                style = MaterialTheme.typography.bodySmall,
                                color = MaterialTheme.colorScheme.onSurfaceVariant,
                            )
                        }
                        Text(Format.sen(invoice.totalPaidSen), style = MaterialTheme.typography.titleSmall)
                    }
                    Text(
                        "${invoice.issuerName} · SSM ${invoice.issuerRegNo}",
                        style = MaterialTheme.typography.labelSmall,
                        color = MaterialTheme.colorScheme.onSurfaceVariant,
                        modifier = Modifier.padding(top = 8.dp),
                    )
                }
            }
        }
    }
}

@Composable
fun FavoritesScreen(vm: AppViewModel, nav: NavHostController, onBack: () -> Unit) {
    val items = vm.products.filter { it.id in vm.favorites }
    DetailScaffold(title = stringResource(R.string.me_favorites), onBack = onBack) { padding ->
        if (items.isEmpty()) {
            Empty(padding, R.string.shop_empty)
            return@DetailScaffold
        }
        LazyVerticalGrid(
            columns = GridCells.Adaptive(160.dp),
            contentPadding = PaddingValues(Dimens.screenPadding, padding.calculateTopPadding() + 8.dp, Dimens.screenPadding, 32.dp),
            horizontalArrangement = Arrangement.spacedBy(12.dp),
            verticalArrangement = Arrangement.spacedBy(12.dp),
        ) {
            items(items, key = { it.id }) { product ->
                ProductCard(product, vm.currentRole) { nav.navigate(Routes.product(product.id)) }
            }
        }
    }
}

/**
 * Agent commission wallet: so_agent_commission_balances + so_commissions.
 * Commission unlocks after the 14-day cooling-off period; payouts from RM100 after finance approval.
 */
@Composable
fun WalletScreen(vm: AppViewModel, onBack: () -> Unit) {
    val balance = vm.commissionBalance
    val status = LocalStatusColors.current
    DetailScaffold(title = stringResource(R.string.me_wallet), onBack = onBack) { padding ->
        LazyColumn(
            contentPadding = PaddingValues(Dimens.screenPadding, padding.calculateTopPadding() + 8.dp, Dimens.screenPadding, 32.dp),
            verticalArrangement = Arrangement.spacedBy(12.dp),
        ) {
            item {
                Column(verticalArrangement = Arrangement.spacedBy(12.dp)) {
                    Row(horizontalArrangement = Arrangement.spacedBy(12.dp)) {
                        StatTile(stringResource(R.string.wallet_available), Format.sen(balance.availableSen), Icons.Rounded.AccountBalanceWallet, Modifier.weight(1f))
                        StatTile(stringResource(R.string.wallet_pending), Format.sen(balance.pendingSen), Icons.Rounded.HourglassTop, Modifier.weight(1f))
                    }
                    Row(horizontalArrangement = Arrangement.spacedBy(12.dp)) {
                        StatTile(stringResource(R.string.wallet_approved), Format.sen(balance.approvedSen), Icons.Rounded.Verified, Modifier.weight(1f))
                        StatTile(stringResource(R.string.wallet_paid), Format.sen(balance.paidSen), Icons.Rounded.Payments, Modifier.weight(1f))
                    }
                }
            }
            item {
                AppCard {
                    Text(stringResource(R.string.wallet_threshold, Format.sen(balance.thresholdSen)), style = MaterialTheme.typography.titleSmall)
                    Spacer(Modifier.padding(top = 6.dp))
                    Text(stringResource(R.string.wallet_rules), style = MaterialTheme.typography.bodySmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
                    if (balance.canRequestPayout) {
                        Row(Modifier.padding(top = 10.dp), verticalAlignment = Alignment.CenterVertically) {
                            androidx.compose.material3.Icon(Icons.Rounded.CheckCircle, null, tint = status.green)
                            Spacer(Modifier.width(8.dp))
                            Text(stringResource(R.string.wallet_can_request), style = MaterialTheme.typography.bodySmall)
                        }
                    }
                }
            }
            if (vm.commissions.isEmpty()) {
                item {
                    Box(Modifier.fillMaxWidth().padding(top = 40.dp), contentAlignment = Alignment.Center) {
                        Text(stringResource(R.string.wallet_empty), color = MaterialTheme.colorScheme.onSurfaceVariant)
                    }
                }
            }
            items(vm.commissions, key = { it.id }) { c ->
                val product = c.sku?.let { vm.product(it) }
                AppCard(padding = 14.dp) {
                    Row(verticalAlignment = Alignment.CenterVertically) {
                        Column(Modifier.weight(1f)) {
                            Text(product?.name ?: c.sku ?: "—", style = MaterialTheme.typography.titleSmall)
                            val sub = if (c.status == CommissionStatus.PENDING) {
                                stringResource(R.string.wallet_unlocks, Format.date(c.coolingOffUntil.atZone(ZoneId.systemDefault()).toLocalDate()))
                            } else {
                                Format.relative(c.earnedAt)
                            }
                            Text(sub, style = MaterialTheme.typography.bodySmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
                        }
                        Column(horizontalAlignment = Alignment.End) {
                            Text(Format.sen(c.commissionSen), style = MaterialTheme.typography.titleSmall)
                            StatusBadge(
                                stringResource(c.status.title),
                                when (c.status) {
                                    CommissionStatus.PAID, CommissionStatus.AVAILABLE -> status.green
                                    CommissionStatus.PENDING, CommissionStatus.APPROVED -> status.orange
                                    CommissionStatus.REVERSED -> MaterialTheme.colorScheme.onSurfaceVariant
                                },
                            )
                        }
                    }
                }
            }
        }
    }
}

@Composable
private fun Empty(padding: PaddingValues, text: Int) {
    Box(Modifier.fillMaxSize().padding(padding), contentAlignment = Alignment.Center) {
        Text(stringResource(text), color = MaterialTheme.colorScheme.onSurfaceVariant)
    }
}
