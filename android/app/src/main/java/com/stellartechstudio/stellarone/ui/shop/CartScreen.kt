package com.stellartechstudio.stellarone.ui.shop

import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.navigationBarsPadding
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.Add
import androidx.compose.material.icons.rounded.Remove
import androidx.compose.material.icons.rounded.ShoppingBag
import androidx.compose.material3.AlertDialog
import androidx.compose.material.icons.rounded.Lock
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.ui.platform.LocalContext
import com.stripe.android.PaymentConfiguration
import com.stripe.android.paymentsheet.PaymentSheet
import com.stripe.android.paymentsheet.PaymentSheetResult
import com.stellartechstudio.stellarone.data.Payments
import kotlinx.coroutines.launch
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import com.stellartechstudio.stellarone.R
import com.stellartechstudio.stellarone.data.AppViewModel
import com.stellartechstudio.stellarone.ui.components.AppCard
import com.stellartechstudio.stellarone.ui.components.CircleIconButton
import com.stellartechstudio.stellarone.ui.components.DetailScaffold
import com.stellartechstudio.stellarone.ui.components.Format
import com.stellartechstudio.stellarone.ui.components.IconCircle
import com.stellartechstudio.stellarone.ui.components.PrimaryButton
import com.stellartechstudio.stellarone.ui.theme.Dimens

@Composable
fun CartScreen(vm: AppViewModel, onBack: () -> Unit) {
    var orderPlaced by remember { mutableStateOf(false) }
    var preparing by remember { mutableStateOf(false) }
    var errorText by remember { mutableStateOf<Int?>(null) }
    val context = LocalContext.current
    val scope = rememberCoroutineScope()

    // Stripe's native payment sheet (cards, FPX, GrabPay… as enabled in the Stripe Dashboard).
    val paymentSheet = PaymentSheet.Builder { result ->
        when (result) {
            is PaymentSheetResult.Completed -> {
                vm.checkout()
                orderPlaced = true
            }
            is PaymentSheetResult.Failed -> errorText = R.string.pay_failed
            is PaymentSheetResult.Canceled -> Unit
        }
    }.build()
    val merchant = stringResource(R.string.app_name)

    fun pay() {
        preparing = true
        scope.launch {
            try {
                val session = Payments.createSession(vm.api, vm.cartLines)
                PaymentConfiguration.init(context, session.publishableKey)
                paymentSheet.presentWithPaymentIntent(
                    session.clientSecret,
                    PaymentSheet.Configuration.Builder(merchant)
                        .allowsDelayedPaymentMethods(true)
                        .build(),
                )
            } catch (e: Payments.Error) {
                errorText = when (e) {
                    Payments.Error.NotConfigured -> R.string.pay_unavailable
                    Payments.Error.Network -> R.string.pay_network
                    Payments.Error.SignedOut -> R.string.common_error
                    is Payments.Error.Server -> R.string.pay_failed
                }
            } finally {
                preparing = false
            }
        }
    }

    DetailScaffold(
        title = stringResource(R.string.shop_cart),
        onBack = onBack,
        bottomBar = {
            if (vm.cartLines.isNotEmpty()) {
                Column(
                    Modifier
                        .fillMaxWidth()
                        .navigationBarsPadding()
                        .padding(Dimens.screenPadding),
                    verticalArrangement = Arrangement.spacedBy(12.dp),
                ) {
                    Row(verticalAlignment = Alignment.CenterVertically) {
                        Text(stringResource(R.string.shop_total), color = MaterialTheme.colorScheme.onSurfaceVariant, modifier = Modifier.weight(1f))
                        Text(Format.sen(vm.cartLines.sumOf { it.product.priceSen * it.quantity }), style = MaterialTheme.typography.titleMedium)
                    }
                    if (vm.cartDueNowSen != vm.cartLines.sumOf { it.product.priceSen * it.quantity }) {
                        Row(verticalAlignment = Alignment.CenterVertically) {
                            Text(stringResource(R.string.shop_due_now), color = MaterialTheme.colorScheme.onSurfaceVariant, modifier = Modifier.weight(1f))
                            Text(Format.sen(vm.cartDueNowSen), style = MaterialTheme.typography.titleLarge)
                        }
                    }
                    Text(
                        stringResource(R.string.shop_tax_note),
                        style = MaterialTheme.typography.labelSmall,
                        color = MaterialTheme.colorScheme.onSurfaceVariant,
                    )
                    PrimaryButton(
                        stringResource(if (preparing) R.string.pay_preparing else R.string.shop_checkout),
                        onClick = ::pay,
                        enabled = !preparing,
                        icon = Icons.Rounded.Lock,
                        modifier = Modifier.fillMaxWidth(),
                    )
                    Text(
                        stringResource(R.string.pay_secure),
                        style = MaterialTheme.typography.labelSmall,
                        color = MaterialTheme.colorScheme.onSurfaceVariant,
                        textAlign = TextAlign.Center,
                        modifier = Modifier.fillMaxWidth(),
                    )
                }
            }
        },
    ) { padding ->
        if (vm.cartLines.isEmpty()) {
            Box(Modifier.fillMaxSize().padding(padding), contentAlignment = Alignment.Center) {
                Column(horizontalAlignment = Alignment.CenterHorizontally) {
                    Icon(Icons.Rounded.ShoppingBag, null, tint = MaterialTheme.colorScheme.onSurfaceVariant, modifier = Modifier.padding(bottom = 12.dp))
                    Text(stringResource(R.string.shop_cart_empty), style = MaterialTheme.typography.titleMedium, textAlign = TextAlign.Center)
                }
            }
        } else {
            LazyColumn(
                contentPadding = PaddingValues(
                    start = Dimens.screenPadding,
                    end = Dimens.screenPadding,
                    top = padding.calculateTopPadding() + 8.dp,
                    bottom = padding.calculateBottomPadding(),
                ),
                verticalArrangement = Arrangement.spacedBy(10.dp),
            ) {
                items(vm.cartLines, key = { it.product.id }) { line ->
                    AppCard(padding = 12.dp) {
                        Row(verticalAlignment = Alignment.CenterVertically) {
                            IconCircle(line.product.icon, size = 48.dp)
                            Column(Modifier.weight(1f).padding(horizontal = 12.dp)) {
                                Text(line.product.name, style = MaterialTheme.typography.titleSmall)
                                Text(Format.sen(line.product.priceSen), style = MaterialTheme.typography.bodySmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
                                Text(
                                    stringResource(if (line.product.isDeposit) R.string.shop_pay_deposit else R.string.shop_pay_full),
                                    style = MaterialTheme.typography.labelSmall,
                                    color = MaterialTheme.colorScheme.onSurfaceVariant,
                                )
                            }
                            Row(
                                Modifier.clip(CircleShape).background(MaterialTheme.colorScheme.background).padding(3.dp),
                                verticalAlignment = Alignment.CenterVertically,
                            ) {
                                CircleIconButton(Icons.Rounded.Remove, null, { vm.setQuantity(line.product, line.quantity - 1) }, size = 30.dp)
                                Text("${line.quantity}", style = MaterialTheme.typography.titleSmall, textAlign = TextAlign.Center, modifier = Modifier.widthIn(min = 28.dp))
                                CircleIconButton(Icons.Rounded.Add, null, { vm.setQuantity(line.product, line.quantity + 1) }, size = 30.dp, filled = true)
                            }
                        }
                    }
                }
            }
        }
    }

    errorText?.let { message ->
        AlertDialog(
            onDismissRequest = { errorText = null },
            confirmButton = {
                TextButton(onClick = { errorText = null }) { Text(stringResource(R.string.common_done), color = MaterialTheme.colorScheme.onSurface) }
            },
            text = { Text(stringResource(message)) },
            containerColor = MaterialTheme.colorScheme.background,
        )
    }

    if (orderPlaced) {
        AlertDialog(
            onDismissRequest = { orderPlaced = false; onBack() },
            confirmButton = {
                TextButton(onClick = { orderPlaced = false; onBack() }) { Text(stringResource(R.string.common_done)) }
            },
            title = { Text(stringResource(R.string.shop_order_placed)) },
            containerColor = MaterialTheme.colorScheme.background,
        )
    }
}
