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
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.material3.Switch
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import com.stellartechstudio.stellarone.data.Localized
import kotlinx.coroutines.launch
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

/**
 * Admin-only bottom sheet to create or edit a so_products row (RLS: admin only).
 * Collection rule follows the catalog policy: RM3,000 and below = full payment,
 * RM3,888 and above = 50% deposit; prices in between are rejected.
 */
@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun ProductEditorSheet(vm: AppViewModel, original: Product?, onDismiss: () -> Unit) {
    var sku by remember { mutableStateOf(original?.id.orEmpty()) }
    var nameZh by remember { mutableStateOf(original?.names?.zh.orEmpty()) }
    var nameEn by remember { mutableStateOf(original?.names?.en.orEmpty()) }
    var nameMs by remember { mutableStateOf(original?.names?.ms.orEmpty()) }
    var category by remember { mutableStateOf(original?.category ?: ProductCategory.WEBSITE) }
    var price by remember { mutableStateOf(original?.let { (it.priceSen / 100).toString() }.orEmpty()) }
    var rate by remember { mutableStateOf(original?.commissionRate?.let { (it * 100).toBigDecimal().stripTrailingZeros().toPlainString() }.orEmpty()) }
    var stock by remember { mutableStateOf(original?.stock?.toString().orEmpty()) }
    var active by remember { mutableStateOf(original?.active ?: true) }
    var saving by remember { mutableStateOf(false) }
    var failed by remember { mutableStateOf(false) }
    val scope = rememberCoroutineScope()

    val priceSen = price.toLongOrNull()?.times(100)
    val priceOk = priceSen != null && priceSen > 0 && (priceSen <= 300_000 || priceSen >= 388_800)
    val rateValue = rate.toDoubleOrNull()?.div(100)
    val rateOk = rate.isBlank() || (rateValue != null && rateValue in 0.05..0.10)
    val skuOk = Regex("^[A-Za-z0-9][A-Za-z0-9_-]{1,39}$").matches(sku)
    val namesOk = listOf(nameZh, nameEn, nameMs).all { it.isNotBlank() && !it.contains("起") }
    val canSave = !saving && skuOk && namesOk && priceOk && rateOk

    ModalBottomSheet(
        onDismissRequest = onDismiss,
        sheetState = rememberModalBottomSheetState(skipPartiallyExpanded = true),
        containerColor = MaterialTheme.colorScheme.background,
    ) {
        Column(
            Modifier
                .padding(horizontal = Dimens.screenPadding)
                .navigationBarsPadding()
                .verticalScroll(rememberScrollState())
                .padding(bottom = 16.dp),
            verticalArrangement = Arrangement.spacedBy(14.dp),
        ) {
            Text(
                stringResource(if (original == null) R.string.shop_new_product else R.string.shop_edit_product),
                style = MaterialTheme.typography.titleLarge,
            )
            if (original == null) CapsuleField(sku, { sku = it.trim().take(40) }, stringResource(R.string.shop_sku))
            CapsuleField(nameZh, { nameZh = it.take(120) }, stringResource(R.string.shop_name) + " · 中文")
            CapsuleField(nameEn, { nameEn = it.take(120) }, stringResource(R.string.shop_name) + " · English")
            CapsuleField(nameMs, { nameMs = it.take(120) }, stringResource(R.string.shop_name) + " · Melayu")
            CapsuleField(
                price,
                { price = it.filter(Char::isDigit).take(7) },
                stringResource(R.string.shop_price),
                keyboardOptions = KeyboardOptions(keyboardType = KeyboardType.Number),
            )
            if (priceSen != null && priceOk) {
                Text(
                    stringResource(if (priceSen >= 388_800) R.string.shop_pay_deposit else R.string.shop_pay_full),
                    style = MaterialTheme.typography.bodySmall,
                    color = MaterialTheme.colorScheme.onSurfaceVariant,
                )
            }
            CapsuleField(
                rate,
                { rate = it.filter { c -> c.isDigit() || c == '.' }.take(5) },
                stringResource(R.string.shop_commission_rate),
                keyboardOptions = KeyboardOptions(keyboardType = KeyboardType.Decimal),
            )
            CapsuleField(
                stock,
                { stock = it.filter(Char::isDigit).take(6) },
                stringResource(R.string.shop_stock_field),
                keyboardOptions = KeyboardOptions(keyboardType = KeyboardType.Number),
            )
            Text(stringResource(R.string.shop_category), style = MaterialTheme.typography.labelLarge, color = MaterialTheme.colorScheme.onSurfaceVariant)
            LazyRow(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                items(ProductCategory.entries) { item ->
                    Chip(stringResource(item.title), category == item, { category = item }, icon = item.icon)
                }
            }
            Row(verticalAlignment = Alignment.CenterVertically) {
                Text(stringResource(if (active) R.string.shop_listed else R.string.shop_unlisted), modifier = Modifier.weight(1f))
                Switch(checked = active, onCheckedChange = { active = it })
            }
            if (failed) Text(stringResource(R.string.common_error), color = MaterialTheme.colorScheme.error, style = MaterialTheme.typography.bodySmall)
            PrimaryButton(
                stringResource(R.string.common_save),
                enabled = canSave,
                onClick = {
                    val sen = priceSen ?: return@PrimaryButton
                    val product = (original ?: Product(id = sku, names = Localized.same(""), category = category, priceSen = sen, rank = 100)).copy(
                        names = Localized(nameZh.trim(), nameEn.trim(), nameMs.trim()),
                        category = category,
                        priceSen = sen,
                        depositRatio = if (sen >= 388_800) 0.5 else 1.0,
                        commissionRate = rateValue,
                        stock = stock.toIntOrNull(),
                        active = active,
                    )
                    saving = true
                    failed = false
                    scope.launch {
                        val ok = vm.saveProduct(product, isNew = original == null)
                        saving = false
                        if (ok) onDismiss() else failed = true
                    }
                },
                modifier = Modifier.fillMaxWidth(),
            )
        }
    }
}
