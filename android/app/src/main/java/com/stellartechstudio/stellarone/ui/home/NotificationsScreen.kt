package com.stellartechstudio.stellarone.ui.home

import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.DoneAll
import androidx.compose.material.icons.rounded.NotificationsNone
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import com.stellartechstudio.stellarone.R
import com.stellartechstudio.stellarone.data.AppNotification
import com.stellartechstudio.stellarone.data.AppViewModel
import com.stellartechstudio.stellarone.ui.components.CircleIconButton
import com.stellartechstudio.stellarone.ui.components.DetailScaffold
import com.stellartechstudio.stellarone.ui.components.Format
import com.stellartechstudio.stellarone.ui.components.IconCircle
import com.stellartechstudio.stellarone.ui.theme.Dimens

@Composable
fun NotificationsScreen(vm: AppViewModel, onBack: () -> Unit) {
    DetailScaffold(
        title = stringResource(R.string.me_notifications),
        onBack = onBack,
        actions = {
            if (vm.unreadCount > 0) {
                CircleIconButton(
                    Icons.Rounded.DoneAll,
                    stringResource(R.string.notifications_mark_all),
                    vm::markAllRead,
                    size = 40.dp,
                    modifier = Modifier.padding(end = 8.dp),
                )
            }
        },
    ) { padding ->
        if (vm.notifications.isEmpty()) {
            Column(Modifier.fillMaxSize().padding(padding), verticalArrangement = Arrangement.Center, horizontalAlignment = Alignment.CenterHorizontally) {
                Icon(Icons.Rounded.NotificationsNone, null, Modifier.size(44.dp), tint = MaterialTheme.colorScheme.onSurfaceVariant)
                Spacer(Modifier.height(12.dp))
                Text(stringResource(R.string.notifications_empty), color = MaterialTheme.colorScheme.onSurfaceVariant)
            }
            return@DetailScaffold
        }
        LazyColumn(
            contentPadding = PaddingValues(
                start = Dimens.screenPadding,
                end = Dimens.screenPadding,
                top = padding.calculateTopPadding() + 8.dp,
                bottom = 32.dp,
            ),
            verticalArrangement = Arrangement.spacedBy(10.dp),
        ) {
            items(vm.notifications, key = { it.id }) { item ->
                NotificationRow(item) { vm.markRead(item) }
            }
        }
    }
}

@Composable
private fun NotificationRow(item: AppNotification, onClick: () -> Unit) {
    val context = androidx.compose.ui.platform.LocalContext.current
    // Notifications store i18n keys (shared/i18n/strings.tsv); unknown keys fall back to the raw key.
    fun text(key: String, vararg args: Any): String {
        @Suppress("DiscouragedApi")
        val id = context.resources.getIdentifier(key.replace('.', '_'), "string", context.packageName)
        return if (id == 0) key else context.getString(id, *args)
    }
    val title = text(item.titleKey)
    val body = item.bodyKey?.let { text(it, *item.args.toTypedArray()) }
    Row(
        Modifier
            .fillMaxWidth()
            .clip(RoundedCornerShape(Dimens.cardRadius))
            .background(MaterialTheme.colorScheme.surfaceContainer)
            .clickable(onClick = onClick)
            .padding(14.dp),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        IconCircle(item.icon, size = 40.dp)
        Column(Modifier.weight(1f).padding(horizontal = 12.dp), verticalArrangement = Arrangement.spacedBy(2.dp)) {
            Text(
                title,
                style = MaterialTheme.typography.bodyMedium,
                fontWeight = if (item.read) FontWeight.Normal else FontWeight.SemiBold,
            )
            body?.let { Text(it, style = MaterialTheme.typography.bodySmall) }
            Text(Format.relative(item.time), style = MaterialTheme.typography.bodySmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
        }
        if (!item.read) Box(Modifier.size(8.dp).clip(CircleShape).background(Color(0xFFFF3B30)))
    }
}
