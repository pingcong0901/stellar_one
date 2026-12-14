package com.stellartechstudio.stellarone.ui.shop

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.navigationBarsPadding
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.Edit
import androidx.compose.material.icons.rounded.Favorite
import androidx.compose.material.icons.rounded.FavoriteBorder
import androidx.compose.material.icons.rounded.Share
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.hapticfeedback.HapticFeedbackType
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalHapticFeedback
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.unit.dp
import androidx.navigation.NavHostController
import com.stellartechstudio.stellarone.R
import com.stellartechstudio.stellarone.data.AppViewModel
import com.stellartechstudio.stellarone.data.MockData
import com.stellartechstudio.stellarone.data.Role
import com.stellartechstudio.stellarone.ui.Routes
import com.stellartechstudio.stellarone.ui.components.CircleIconButton
import com.stellartechstudio.stellarone.ui.components.DetailScaffold
import com.stellartechstudio.stellarone.ui.components.Format
import com.stellartechstudio.stellarone.ui.components.PrimaryButton
import com.stellartechstudio.stellarone.ui.components.ProductArtwork
import com.stellartechstudio.stellarone.ui.components.SecondaryButton
import com.stellartechstudio.stellarone.ui.components.StatusBadge
import com.stellartechstudio.stellarone.ui.home.shareText
import com.stellartechstudio.stellarone.ui.theme.Dimens
import com.stellartechstudio.stellarone.ui.theme.LocalStatusColors

@Composable
fun ProductDetailScreen(vm: AppViewModel, productId: String, nav: NavHostController, onBack: () -> Unit) {
    val product = vm.product(productId)
    var added by remember { mutableStateOf(false) }
    var showEditor by remember { mutableStateOf(false) }
    val haptics = LocalHapticFeedback.current
    val context = LocalContext.current
    val status = LocalStatusColors.current

    DetailScaffold(
        title = product?.name.orEmpty(),
        onBack = onBack,
        bottomBar = {
            if (product == null) return@DetailScaffold
            Row(
                Modifier
                    .fillMaxWidth()
                    .navigationBarsPadding()
                    .padding(horizontal = Dimens.screenPadding, vertical = 12.dp),
                horizontalArrangement = Arrangement.spacedBy(12.dp),
                verticalAlignment = Alignment.CenterVertically,
            ) {
                when (vm.currentRole) {
                    Role.CUSTOMER -> {
                        val fav = product.id in vm.favorites
                        CircleIconButton(
                            if (fav) Icons.Rounded.Favorite else Icons.Rounded.FavoriteBorder,
                            stringResource(R.string.me_favorites),
                            { vm.toggleFavorite(product) },
                            size = 52.dp,
                        )
                        SecondaryButton(
                            stringResource(if (added) R.string.shop_added else R.string.shop_add_to_cart),
                            onClick = {
                                vm.addToCart(product)
                                added = true
                                haptics.performHapticFeedback(HapticFeedbackType.LongPress)
                            },
                            modifier = Modifier.weight(1f),
                        )
                        PrimaryButton(
                            stringResource(R.string.shop_buy_now),
                            onClick = {
                                vm.addToCart(product)
                                nav.navigate(Routes.CART)
                            },
                            modifier = Modifier.weight(1f),
                        )
                    }
                    Role.AGENT -> {
                        val title = stringResource(R.string.shop_share_with_client)
                        val desc = stringResource(product.description)
                        PrimaryButton(
                            title,
                            onClick = { shareText(context, title, "${product.name} — $desc\n${MockData.CATALOG_URL}") },
                            icon = Icons.Rounded.Share,
                            modifier = Modifier.fillMaxWidth(),
                        )
                    }
                    Role.ADMIN -> PrimaryButton(
                        stringResource(R.string.shop_edit_product),
                        onClick = { showEditor = true },
                        icon = Icons.Rounded.Edit,
                        modifier = Modifier.fillMaxWidth(),
                    )
                }
            }
        },
    ) { padding ->
        if (product == null) {
            Box(Modifier.fillMaxSize().padding(padding), contentAlignment = Alignment.Center) {
                Text(stringResource(R.string.shop_empty))
            }
            return@DetailScaffold
        }
        Column(
            Modifier
                .padding(padding)
                .verticalScroll(rememberScrollState())
                .padding(horizontal = Dimens.screenPadding, vertical = 8.dp),
            verticalArrangement = Arrangement.spacedBy(24.dp),
        ) {
            ProductArtwork(product.icon, height = 280.dp, radius = 28.dp, container = MaterialTheme.colorScheme.surfaceContainer)
            Column(verticalArrangement = Arrangement.spacedBy(8.dp)) {
                StatusBadge(stringResource(product.category.title))
                Text(product.name, style = MaterialTheme.typography.headlineLarge)
                Text(Format.money(product.price), style = MaterialTheme.typography.titleLarge.copy(fontWeight = androidx.compose.ui.text.font.FontWeight.Normal))
                if (vm.currentRole == Role.AGENT) {
                    Text(stringResource(R.string.shop_commission, Format.money(product.commission)), style = MaterialTheme.typography.titleSmall, color = status.green)
                }
                if (vm.currentRole == Role.ADMIN) {
                    Text(stringResource(R.string.shop_stock, product.stock), color = MaterialTheme.colorScheme.onSurfaceVariant)
                }
            }
            Column(verticalArrangement = Arrangement.spacedBy(8.dp)) {
                Text(stringResource(R.string.shop_details), style = MaterialTheme.typography.titleMedium)
                Text(stringResource(product.description), color = MaterialTheme.colorScheme.onSurfaceVariant, style = MaterialTheme.typography.bodyLarge)
            }
        }
    }

    if (showEditor && product != null) {
        ProductEditorSheet(vm, original = product, onDismiss = { showEditor = false })
    }
}
