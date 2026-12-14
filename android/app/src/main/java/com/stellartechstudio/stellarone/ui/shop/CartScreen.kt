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
                        Text(Format.money(vm.cartTotal), style = MaterialTheme.typography.titleLarge)
                    }
                    PrimaryButton(
                        stringResource(R.string.shop_checkout),
                        onClick = {
                            vm.checkout()
                            orderPlaced = true
                        },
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
                                Text(Format.money(line.product.price), style = MaterialTheme.typography.bodySmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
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
