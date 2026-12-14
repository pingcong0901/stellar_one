package com.stellartechstudio.stellarone.ui.shop

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.automirrored.rounded.Sort
import androidx.compose.material.icons.rounded.Check
import androidx.compose.material3.DropdownMenu
import androidx.compose.material3.DropdownMenuItem
import com.stellartechstudio.stellarone.data.ProductSort
import com.stellartechstudio.stellarone.ui.components.CircleIconButton
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.lazy.LazyRow
import androidx.compose.foundation.lazy.grid.GridCells
import androidx.compose.foundation.lazy.grid.GridItemSpan
import androidx.compose.foundation.lazy.grid.LazyVerticalGrid
import androidx.compose.foundation.lazy.grid.items
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.Add
import androidx.compose.material.icons.rounded.Search
import androidx.compose.material.icons.rounded.Share
import androidx.compose.material.icons.rounded.ShoppingBag
import androidx.compose.material3.Badge
import androidx.compose.material3.BadgedBox
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.material3.TextField
import androidx.compose.material3.TextFieldDefaults
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.text.input.ImeAction
import androidx.compose.ui.unit.dp
import androidx.navigation.NavHostController
import com.stellartechstudio.stellarone.R
import com.stellartechstudio.stellarone.data.AppViewModel
import com.stellartechstudio.stellarone.data.MockData
import com.stellartechstudio.stellarone.data.Product
import com.stellartechstudio.stellarone.data.ProductCategory
import com.stellartechstudio.stellarone.data.Role
import com.stellartechstudio.stellarone.ui.Routes
import com.stellartechstudio.stellarone.ui.components.AppCard
import com.stellartechstudio.stellarone.ui.components.Chip
import com.stellartechstudio.stellarone.ui.components.Format
import com.stellartechstudio.stellarone.ui.components.ProductArtwork
import com.stellartechstudio.stellarone.ui.components.TabScaffold
import com.stellartechstudio.stellarone.ui.home.shareText
import com.stellartechstudio.stellarone.ui.theme.Dimens
import com.stellartechstudio.stellarone.ui.theme.LocalStatusColors

@Composable
fun ShopScreen(vm: AppViewModel, nav: NavHostController) {
    var query by rememberSaveable { mutableStateOf("") }
    var category by rememberSaveable { mutableStateOf<ProductCategory?>(null) }
    var sort by rememberSaveable { mutableStateOf(ProductSort.FEATURED) }
    var showEditor by remember { mutableStateOf(false) }
    val context = LocalContext.current
    val shareTitle = stringResource(R.string.home_share_catalog)

    val filtered = sort.sort(
        vm.products.filter {
            (category == null || it.category == category) && (query.isBlank() || it.name.contains(query, ignoreCase = true))
        },
    )

    TabScaffold(
        title = stringResource(R.string.tab_shop),
        actions = {
            when (vm.currentRole) {
                Role.CUSTOMER -> IconButton(onClick = { nav.navigate(Routes.CART) }) {
                    BadgedBox(badge = { if (vm.cartCount > 0) Badge { Text("${vm.cartCount}") } }) {
                        Icon(Icons.Rounded.ShoppingBag, stringResource(R.string.shop_cart))
                    }
                }
                Role.AGENT -> IconButton(onClick = { shareText(context, shareTitle, MockData.CATALOG_URL) }) {
                    Icon(Icons.Rounded.Share, shareTitle)
                }
                Role.ADMIN -> IconButton(onClick = { showEditor = true }) {
                    Icon(Icons.Rounded.Add, stringResource(R.string.shop_new_product))
                }
            }
        },
    ) { padding ->
        LazyVerticalGrid(
            columns = GridCells.Adaptive(160.dp),
            contentPadding = PaddingValues(
                start = Dimens.screenPadding,
                end = Dimens.screenPadding,
                top = padding.calculateTopPadding(),
                bottom = 32.dp,
            ),
            horizontalArrangement = Arrangement.spacedBy(12.dp),
            verticalArrangement = Arrangement.spacedBy(12.dp),
        ) {
            item(span = { GridItemSpan(maxLineSpan) }) {
                TextField(
                    value = query,
                    onValueChange = { query = it },
                    placeholder = { Text(stringResource(R.string.shop_search_prompt)) },
                    leadingIcon = { Icon(Icons.Rounded.Search, null) },
                    singleLine = true,
                    shape = CircleShape,
                    keyboardOptions = KeyboardOptions(imeAction = ImeAction.Search),
                    colors = TextFieldDefaults.colors(
                        focusedContainerColor = MaterialTheme.colorScheme.surfaceContainer,
                        unfocusedContainerColor = MaterialTheme.colorScheme.surfaceContainer,
                        focusedIndicatorColor = Color.Transparent,
                        unfocusedIndicatorColor = Color.Transparent,
                    ),
                    modifier = Modifier.fillMaxWidth(),
                )
            }
            item(span = { GridItemSpan(maxLineSpan) }) {
                Row(verticalAlignment = Alignment.CenterVertically) {
                    LazyRow(Modifier.weight(1f), horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                        item { Chip(stringResource(R.string.common_all), category == null, { category = null }) }
                        items(ProductCategory.entries) { item ->
                            Chip(stringResource(item.title), category == item, { category = item }, icon = item.icon)
                        }
                    }
                    Spacer(Modifier.width(8.dp))
                    SortMenu(sort) { sort = it }
                }
            }
            if (filtered.isEmpty()) {
                item(span = { GridItemSpan(maxLineSpan) }) {
                    Box(Modifier.fillMaxWidth().padding(top = 80.dp), contentAlignment = Alignment.Center) {
                        Text(stringResource(R.string.shop_empty), color = MaterialTheme.colorScheme.onSurfaceVariant)
                    }
                }
            }
            items(filtered, key = { it.id }) { product ->
                ProductCard(product, vm.currentRole) { nav.navigate(Routes.product(product.id)) }
            }
        }
    }

    if (showEditor) {
        ProductEditorSheet(vm, original = null, onDismiss = { showEditor = false })
    }
}

/** Circle filter button opening the sort options; filled while a non-default sort is active. */
@Composable
private fun SortMenu(current: ProductSort, onSelect: (ProductSort) -> Unit) {
    var open by remember { mutableStateOf(false) }
    Box {
        CircleIconButton(
            Icons.AutoMirrored.Rounded.Sort,
            stringResource(current.title),
            { open = true },
            size = 40.dp,
            filled = current != ProductSort.FEATURED,
        )
        DropdownMenu(open, onDismissRequest = { open = false }, shape = RoundedCornerShape(20.dp)) {
            ProductSort.entries.forEach { option ->
                DropdownMenuItem(
                    text = { Text(stringResource(option.title)) },
                    trailingIcon = { if (option == current) Icon(Icons.Rounded.Check, null) },
                    onClick = {
                        onSelect(option)
                        open = false
                    },
                )
            }
        }
    }
}

@Composable
fun ProductCard(product: Product, role: Role, modifier: Modifier = Modifier, onClick: () -> Unit) {
    val status = LocalStatusColors.current
    AppCard(modifier, padding = 10.dp, onClick = onClick) {
        ProductArtwork(product.icon)
        Spacer(Modifier.height(10.dp))
        Column(Modifier.padding(horizontal = 4.dp), verticalArrangement = Arrangement.spacedBy(2.dp)) {
            Text(stringResource(product.category.title), style = MaterialTheme.typography.labelSmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
            Text(product.name, style = MaterialTheme.typography.titleSmall, maxLines = 1)
            Text(Format.money(product.price), style = MaterialTheme.typography.bodyMedium)
            when (role) {
                Role.AGENT -> Text(
                    stringResource(R.string.shop_commission, Format.money(product.commission)),
                    style = MaterialTheme.typography.labelMedium,
                    color = status.green,
                )
                Role.ADMIN -> Text(
                    stringResource(R.string.shop_stock, product.stock),
                    style = MaterialTheme.typography.labelMedium,
                    color = if (product.stock < 30) status.orange else MaterialTheme.colorScheme.onSurfaceVariant,
                )
                Role.CUSTOMER -> Text(
                    stringResource(R.string.shop_sold, product.sold),
                    style = MaterialTheme.typography.labelMedium,
                    color = MaterialTheme.colorScheme.onSurfaceVariant,
                )
            }
        }
    }
}
