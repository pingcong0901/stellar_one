package com.stellartechstudio.stellarone.ui.shop

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.navigationBarsPadding
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.lazy.LazyRow
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.Add
import androidx.compose.material.icons.rounded.Remove
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.ModalBottomSheet
import androidx.compose.material3.Text
import androidx.compose.material3.rememberModalBottomSheetState
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.text.input.KeyboardType
import androidx.compose.ui.unit.dp
import com.stellartechstudio.stellarone.R
import com.stellartechstudio.stellarone.data.AppViewModel
import com.stellartechstudio.stellarone.data.Product
import com.stellartechstudio.stellarone.data.ProductCategory
import com.stellartechstudio.stellarone.ui.components.Chip
import com.stellartechstudio.stellarone.ui.components.CircleIconButton
import com.stellartechstudio.stellarone.ui.components.PrimaryButton
import com.stellartechstudio.stellarone.ui.login.CapsuleField
import com.stellartechstudio.stellarone.ui.theme.Dimens

/** Admin-only bottom sheet to create or edit a product. */
@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun ProductEditorSheet(vm: AppViewModel, original: Product?, onDismiss: () -> Unit) {
    var name by remember { mutableStateOf(original?.name.orEmpty()) }
    var category by remember { mutableStateOf(original?.category ?: ProductCategory.SOFTWARE) }
    var price by remember { mutableStateOf(original?.price?.toLong()?.toString().orEmpty()) }
    var stock by remember { mutableIntStateOf(original?.stock ?: 10) }

    ModalBottomSheet(
        onDismissRequest = onDismiss,
        sheetState = rememberModalBottomSheetState(skipPartiallyExpanded = true),
        containerColor = MaterialTheme.colorScheme.background,
    ) {
        Column(
            Modifier
                .padding(horizontal = Dimens.screenPadding)
                .navigationBarsPadding()
                .padding(bottom = 16.dp),
            verticalArrangement = Arrangement.spacedBy(16.dp),
        ) {
            Text(
                stringResource(if (original == null) R.string.shop_new_product else R.string.shop_edit_product),
                style = MaterialTheme.typography.titleLarge,
            )
            CapsuleField(name, { name = it }, stringResource(R.string.shop_name))
            CapsuleField(
                price,
                { price = it.filter(Char::isDigit) },
                stringResource(R.string.shop_price),
                keyboardOptions = KeyboardOptions(keyboardType = KeyboardType.Number),
            )
            Text(stringResource(R.string.shop_category), style = MaterialTheme.typography.labelLarge, color = MaterialTheme.colorScheme.onSurfaceVariant)
            LazyRow(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                items(ProductCategory.entries) { item ->
                    Chip(stringResource(item.title), category == item, { category = item }, icon = item.icon)
                }
            }
            Row(verticalAlignment = Alignment.CenterVertically) {
                Text(stringResource(R.string.shop_stock, stock), modifier = Modifier.weight(1f))
                CircleIconButton(Icons.Rounded.Remove, null, { if (stock > 0) stock-- }, size = 36.dp)
                CircleIconButton(Icons.Rounded.Add, null, { stock++ }, size = 36.dp, filled = true, modifier = Modifier.padding(start = 8.dp))
            }
            PrimaryButton(
                stringResource(R.string.common_save),
                enabled = name.isNotBlank(),
                onClick = {
                    val base = original ?: Product(
                        id = vm.newProductId(),
                        name = "",
                        category = category,
                        price = 0.0,
                        commissionRate = 0.1,
                        stock = 0,
                        icon = category.icon,
                        description = R.string.product_care_desc,
                    )
                    vm.upsert(
                        base.copy(
                            name = name.trim(),
                            category = category,
                            price = price.toDoubleOrNull() ?: 0.0,
                            stock = stock,
                            icon = if (original == null) category.icon else base.icon,
                        ),
                    )
                    onDismiss()
                },
                modifier = Modifier.fillMaxWidth(),
            )
        }
    }
}
