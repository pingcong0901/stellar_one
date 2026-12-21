package com.stellartechstudio.stellarone.ui.me

import androidx.appcompat.app.AppCompatDelegate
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
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.selection.selectable
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.rounded.Help
import androidx.compose.material.icons.automirrored.rounded.KeyboardArrowRight
import androidx.compose.material.icons.automirrored.rounded.Logout
import androidx.compose.material.icons.automirrored.rounded.ReceiptLong
import androidx.compose.material.icons.automirrored.rounded.ShowChart
import androidx.compose.material.icons.rounded.AccountBalanceWallet
import androidx.compose.material.icons.rounded.AutoAwesome
import androidx.compose.material.icons.rounded.Contrast
import androidx.compose.material.icons.rounded.Favorite
import androidx.compose.material.icons.rounded.Groups
import androidx.compose.material.icons.rounded.Inventory2
import androidx.compose.material.icons.rounded.Language
import androidx.compose.material.icons.rounded.LocationOn
import androidx.compose.material.icons.rounded.ManageAccounts
import androidx.compose.material.icons.rounded.Notifications
import androidx.compose.material.icons.rounded.PieChart
import androidx.compose.material.icons.rounded.Share
import androidx.compose.material.icons.rounded.ShoppingBag
import androidx.compose.material.icons.rounded.SwapHoriz
import androidx.compose.material.icons.rounded.ConfirmationNumber
import androidx.compose.material.icons.rounded.VerifiedUser
import androidx.compose.material.icons.rounded.WorkspacePremium
import androidx.compose.ui.graphics.Color
import com.stellartechstudio.stellarone.data.membership
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.Button
import androidx.compose.material3.ButtonDefaults
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.RadioButton
import androidx.compose.material3.RadioButtonDefaults
import androidx.compose.material3.Switch
import androidx.compose.material3.SwitchDefaults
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
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.semantics.Role as SemanticsRole
import androidx.compose.ui.unit.dp
import androidx.core.os.LocaleListCompat
import androidx.navigation.NavHostController
import com.stellartechstudio.stellarone.BuildConfig
import com.stellartechstudio.stellarone.R
import com.stellartechstudio.stellarone.data.AppViewModel
import com.stellartechstudio.stellarone.data.AppearanceMode
import com.stellartechstudio.stellarone.data.Links
import com.stellartechstudio.stellarone.data.Backend
import com.stellartechstudio.stellarone.ui.login.openUrl
import com.stellartechstudio.stellarone.ui.login.sendEmail
import kotlinx.coroutines.launch
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.material.icons.rounded.Shield
import androidx.compose.material.icons.rounded.Description
import androidx.compose.material.icons.rounded.Info
import androidx.compose.material.icons.rounded.Email
import com.stellartechstudio.stellarone.data.Role
import com.stellartechstudio.stellarone.ui.Routes
import com.stellartechstudio.stellarone.ui.components.Avatar
import com.stellartechstudio.stellarone.ui.components.CircleIconButton
import com.stellartechstudio.stellarone.ui.components.DetailScaffold
import com.stellartechstudio.stellarone.ui.components.TabScaffold
import com.stellartechstudio.stellarone.ui.home.shareText
import com.stellartechstudio.stellarone.ui.theme.Dimens

private data class MenuItem(val title: Int, val icon: ImageVector, val route: String? = null)

/** Supported in-app languages (tag → native name). Empty tag = follow system. */
private val languages = listOf(
    "" to null,
    "zh-Hans" to "简体中文",
    "en" to "English",
    "ms" to "Bahasa Melayu",
)

@Composable
fun MeScreen(vm: AppViewModel, nav: NavHostController) {
    var showLanguage by remember { mutableStateOf(false) }
    var showDelete by remember { mutableStateOf(false) }
    var deleting by remember { mutableStateOf(false) }
    var deleteError by remember { mutableStateOf<Int?>(null) }
    val scope = rememberCoroutineScope()
    var showAppearance by remember { mutableStateOf(false) }
    val context = LocalContext.current

    val workspace = when (vm.currentRole) {
        Role.CUSTOMER -> listOf(
            MenuItem(R.string.me_orders, Icons.Rounded.ShoppingBag, Routes.ORDERS),
            MenuItem(R.string.me_favorites, Icons.Rounded.Favorite, Routes.FAVORITES),
            MenuItem(R.string.me_addresses, Icons.Rounded.LocationOn),
            MenuItem(R.string.me_invoices, Icons.AutoMirrored.Rounded.ReceiptLong, Routes.INVOICES),
        )
        Role.AGENT -> listOf(
            MenuItem(R.string.me_clients, Icons.Rounded.Groups),
            MenuItem(R.string.me_orders, Icons.Rounded.ShoppingBag, Routes.ORDERS),
            MenuItem(R.string.me_wallet, Icons.Rounded.AccountBalanceWallet, Routes.WALLET),
            MenuItem(R.string.me_performance, Icons.AutoMirrored.Rounded.ShowChart),
        )
        Role.ADMIN -> listOf(
            MenuItem(R.string.me_users, Icons.Rounded.ManageAccounts),
            MenuItem(R.string.me_orders, Icons.Rounded.ShoppingBag, Routes.ORDERS),
            MenuItem(R.string.me_invoices, Icons.AutoMirrored.Rounded.ReceiptLong, Routes.INVOICES),
            MenuItem(R.string.me_agents, Icons.Rounded.VerifiedUser),
            MenuItem(R.string.me_products, Icons.Rounded.Inventory2),
            MenuItem(R.string.me_reports, Icons.Rounded.PieChart),
        )
    }

    TabScaffold(title = stringResource(R.string.tab_me)) { padding ->
        LazyColumn(
            contentPadding = PaddingValues(
                start = Dimens.screenPadding,
                end = Dimens.screenPadding,
                top = padding.calculateTopPadding(),
                bottom = 32.dp,
            ),
            verticalArrangement = Arrangement.spacedBy(24.dp),
        ) {
            item { ProfileCard(vm) { nav.navigate(Routes.PROFILE) } }

            item {
                Group(stringResource(if (vm.currentRole == Role.CUSTOMER) R.string.me_account else R.string.me_workspace)) {
                    workspace.forEachIndexed { i, item ->
                        MenuRow(stringResource(item.title), item.icon, onClick = { nav.navigate(item.route ?: Routes.comingSoon(item.title)) })
                        if (i < workspace.lastIndex || vm.currentRole == Role.AGENT) Divider()
                    }
                    if (vm.currentRole == Role.AGENT) {
                        val code = vm.referralCode
                        val title = stringResource(R.string.me_referral)
                        MenuRow(title, Icons.Rounded.ConfirmationNumber, value = code ?: "—") {
                            if (code != null) {
                                CircleIconButton(Icons.Rounded.Share, title, { shareText(context, title, Links.referral(code)) }, size = 32.dp)
                            }
                        }
                    }
                }
            }

            item {
                Group(stringResource(R.string.me_settings)) {
                    MenuRow(stringResource(R.string.me_language), Icons.Rounded.Language, value = currentLanguageName(), onClick = { showLanguage = true })
                    Divider()
                    MenuRow(stringResource(R.string.me_appearance), Icons.Rounded.Contrast, value = stringResource(vm.appearance.title), onClick = { showAppearance = true })
                    Divider()
                    MenuRow(stringResource(R.string.me_notifications), Icons.Rounded.Notifications, onClick = { vm.setNotifications(!vm.notificationsEnabled) }) {
                        Switch(
                            checked = vm.notificationsEnabled,
                            onCheckedChange = { vm.setNotifications(it) },
                            colors = SwitchDefaults.colors(
                                checkedTrackColor = MaterialTheme.colorScheme.primary,
                                checkedThumbColor = MaterialTheme.colorScheme.onPrimary,
                            ),
                        )
                    }
                    Divider()
                    MenuRow(stringResource(R.string.me_help), Icons.AutoMirrored.Rounded.Help, onClick = { sendEmail(context, Links.SUPPORT_EMAIL) })
                }
            }

            // App Store / Google Play: legal links, support contact and the operating entity.
            item {
                Group(stringResource(R.string.me_legal), footer = stringResource(R.string.me_company)) {
                    MenuRow(stringResource(R.string.me_privacy), Icons.Rounded.Shield, onClick = { openUrl(context, Links.PRIVACY) })
                    Divider()
                    MenuRow(stringResource(R.string.me_terms), Icons.Rounded.Description, onClick = { openUrl(context, Links.TERMS) })
                    Divider()
                    MenuRow(stringResource(R.string.me_deletion_info), Icons.Rounded.Info, onClick = { openUrl(context, Links.ACCOUNT_DELETION) })
                    Divider()
                    MenuRow(stringResource(R.string.me_contact_support), Icons.Rounded.Email, value = Links.SUPPORT_EMAIL, onClick = { sendEmail(context, Links.SUPPORT_EMAIL) })
                }
            }

            item {
                Button(
                    onClick = vm::signOut,
                    shape = CircleShape,
                    colors = ButtonDefaults.buttonColors(
                        containerColor = MaterialTheme.colorScheme.error.copy(alpha = 0.12f),
                        contentColor = MaterialTheme.colorScheme.error,
                    ),
                    modifier = Modifier.fillMaxWidth().height(52.dp),
                ) {
                    Icon(Icons.AutoMirrored.Rounded.Logout, null, Modifier.size(18.dp))
                    Spacer(Modifier.width(8.dp))
                    Text(stringResource(R.string.me_logout), style = MaterialTheme.typography.labelLarge)
                }
            }

            item {
                TextButton(onClick = { showDelete = true }, modifier = Modifier.fillMaxWidth()) {
                    Text(stringResource(R.string.me_delete_account), color = MaterialTheme.colorScheme.error)
                }
            }

            item {
                Column(Modifier.fillMaxWidth(), horizontalAlignment = Alignment.CenterHorizontally) {
                    Text(stringResource(R.string.me_about), style = MaterialTheme.typography.bodySmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
                    Text(
                        stringResource(R.string.me_version, "${BuildConfig.VERSION_NAME} (${BuildConfig.VERSION_CODE})"),
                        style = MaterialTheme.typography.bodySmall,
                        color = MaterialTheme.colorScheme.onSurfaceVariant,
                    )
                }
            }
        }
    }

    if (showLanguage) LanguageDialog(onDismiss = { showLanguage = false })
    if (showAppearance) {
        ChoiceDialog(
            title = stringResource(R.string.me_appearance),
            options = AppearanceMode.entries.map { stringResource(it.title) },
            selectedIndex = vm.appearance.ordinal,
            onSelect = { vm.changeAppearance(AppearanceMode.entries[it]); showAppearance = false },
            onDismiss = { showAppearance = false },
        )
    }
    if (showDelete) {
        AlertDialog(
            onDismissRequest = { if (!deleting) showDelete = false },
            title = { Text(stringResource(R.string.delete_title)) },
            text = {
                Column(verticalArrangement = Arrangement.spacedBy(8.dp)) {
                    Text(stringResource(R.string.delete_message))
                    deleteError?.let { Text(stringResource(it), color = MaterialTheme.colorScheme.error) }
                }
            },
            confirmButton = {
                TextButton(
                    enabled = !deleting,
                    onClick = {
                        deleting = true
                        deleteError = null
                        scope.launch {
                            when (vm.deleteAccount()) {
                                Backend.DeleteResult.Deleted -> showDelete = false
                                Backend.DeleteResult.AgentHasUnsettledCommissions -> deleteError = R.string.delete_agent_unsettled
                                Backend.DeleteResult.Failed -> deleteError = R.string.common_error
                            }
                            deleting = false
                        }
                    },
                ) { Text(stringResource(R.string.delete_confirm), color = MaterialTheme.colorScheme.error) }
            },
            dismissButton = {
                TextButton(enabled = !deleting, onClick = { showDelete = false }) {
                    Text(stringResource(R.string.common_cancel), color = MaterialTheme.colorScheme.onSurface)
                }
            },
            containerColor = MaterialTheme.colorScheme.background,
        )
    }
}

/** Tappable account card: avatar, name, email, role and membership → profile page. */
@Composable
private fun ProfileCard(vm: AppViewModel, onClick: () -> Unit) {
    val gold = Color(0xFFF2C14E)
    Row(
        Modifier
            .fillMaxWidth()
            .clip(RoundedCornerShape(Dimens.cardRadius))
            .background(MaterialTheme.colorScheme.surfaceContainer)
            .clickable(onClick = onClick)
            .padding(16.dp),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        Avatar(vm.profile.name, size = 64.dp, image = vm.avatar)
        Column(Modifier.weight(1f).padding(start = 16.dp), verticalArrangement = Arrangement.spacedBy(4.dp)) {
            Text(vm.profile.name, style = MaterialTheme.typography.titleLarge, maxLines = 1)
            Text(vm.profile.email, style = MaterialTheme.typography.bodyMedium, color = MaterialTheme.colorScheme.onSurfaceVariant, maxLines = 1)
            Row(horizontalArrangement = Arrangement.spacedBy(6.dp), modifier = Modifier.padding(top = 2.dp)) {
                Capsule(stringResource(vm.currentRole.title), vm.currentRole.icon, MaterialTheme.colorScheme.primary, MaterialTheme.colorScheme.onPrimary)
                Capsule(stringResource(vm.currentRole.membership.title), Icons.Rounded.WorkspacePremium, gold, Color.Black)
            }
        }
        Icon(Icons.AutoMirrored.Rounded.KeyboardArrowRight, null, tint = MaterialTheme.colorScheme.onSurfaceVariant)
    }
}

@Composable
private fun Capsule(text: String, icon: ImageVector, container: Color, content: Color) {
    Row(
        Modifier.clip(CircleShape).background(container).padding(horizontal = 10.dp, vertical = 4.dp),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        Icon(icon, null, Modifier.size(14.dp), tint = content)
        Spacer(Modifier.width(4.dp))
        Text(text, style = MaterialTheme.typography.labelMedium, color = content, maxLines = 1)
    }
}

@Composable
private fun Group(title: String?, footer: String? = null, content: @Composable () -> Unit) {
    Column(verticalArrangement = Arrangement.spacedBy(8.dp)) {
        if (title != null) {
            Text(
                title,
                style = MaterialTheme.typography.labelLarge,
                color = MaterialTheme.colorScheme.onSurfaceVariant,
                modifier = Modifier.padding(horizontal = 16.dp),
            )
        }
        Column(
            Modifier
                .clip(RoundedCornerShape(Dimens.cardRadius))
                .background(MaterialTheme.colorScheme.surfaceContainer),
        ) { content() }
        if (footer != null) {
            Text(
                footer,
                style = MaterialTheme.typography.bodySmall,
                color = MaterialTheme.colorScheme.onSurfaceVariant,
                modifier = Modifier.padding(horizontal = 16.dp),
            )
        }
    }
}

@Composable
private fun Divider() = HorizontalDivider(Modifier.padding(start = 62.dp), color = MaterialTheme.colorScheme.outlineVariant)

@Composable
private fun MenuRow(
    title: String,
    icon: ImageVector,
    value: String? = null,
    onClick: (() -> Unit)? = null,
    trailing: (@Composable () -> Unit)? = null,
) {
    Row(
        Modifier
            .fillMaxWidth()
            .then(if (onClick != null) Modifier.clickable(onClick = onClick) else Modifier)
            .padding(horizontal = 16.dp, vertical = 12.dp),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        Box(
            Modifier.size(30.dp).clip(CircleShape).background(MaterialTheme.colorScheme.primary),
            contentAlignment = Alignment.Center,
        ) {
            Icon(icon, null, Modifier.size(16.dp), tint = MaterialTheme.colorScheme.onPrimary)
        }
        Text(title, Modifier.weight(1f).padding(start = 16.dp), style = MaterialTheme.typography.bodyLarge)
        if (value != null) {
            Text(value, color = MaterialTheme.colorScheme.onSurfaceVariant, style = MaterialTheme.typography.bodyMedium)
        }
        when {
            trailing != null -> Box(Modifier.padding(start = 8.dp)) { trailing() }
            onClick != null -> Icon(
                Icons.AutoMirrored.Rounded.KeyboardArrowRight,
                null,
                tint = MaterialTheme.colorScheme.onSurfaceVariant,
                modifier = Modifier.padding(start = 4.dp),
            )
        }
    }
}

@Composable
private fun currentLanguageName(): String {
    val tag = AppCompatDelegate.getApplicationLocales().toLanguageTags()
    return languages.firstOrNull { it.first.isNotEmpty() && tag.startsWith(it.first.substringBefore('-')) }?.second
        ?: stringResource(R.string.lang_system)
}

/** Native per-app language: AppCompat stores it and applies it on every Android version. */
@Composable
private fun LanguageDialog(onDismiss: () -> Unit) {
    val current = AppCompatDelegate.getApplicationLocales().toLanguageTags()
    val selected = languages.indexOfFirst { it.first.isNotEmpty() && current.startsWith(it.first.substringBefore('-')) }.coerceAtLeast(0)
    ChoiceDialog(
        title = stringResource(R.string.me_language),
        options = languages.map { it.second ?: stringResource(R.string.lang_system) },
        selectedIndex = selected,
        onSelect = { index ->
            val tag = languages[index].first
            AppCompatDelegate.setApplicationLocales(
                if (tag.isEmpty()) LocaleListCompat.getEmptyLocaleList() else LocaleListCompat.forLanguageTags(tag),
            )
            onDismiss()
        },
        onDismiss = onDismiss,
    )
}

@Composable
private fun ChoiceDialog(title: String, options: List<String>, selectedIndex: Int, onSelect: (Int) -> Unit, onDismiss: () -> Unit) {
    AlertDialog(
        onDismissRequest = onDismiss,
        title = { Text(title) },
        containerColor = MaterialTheme.colorScheme.background,
        text = {
            Column {
                options.forEachIndexed { index, label ->
                    Row(
                        Modifier
                            .fillMaxWidth()
                            .clip(CircleShape)
                            .selectable(selected = index == selectedIndex, role = SemanticsRole.RadioButton) { onSelect(index) }
                            .padding(horizontal = 8.dp, vertical = 10.dp),
                        verticalAlignment = Alignment.CenterVertically,
                    ) {
                        RadioButton(
                            selected = index == selectedIndex,
                            onClick = null,
                            colors = RadioButtonDefaults.colors(selectedColor = MaterialTheme.colorScheme.primary),
                        )
                        Text(label, Modifier.padding(start = 12.dp), style = MaterialTheme.typography.bodyLarge)
                    }
                }
            }
        },
        confirmButton = {
            TextButton(onClick = onDismiss) { Text(stringResource(R.string.common_cancel), color = MaterialTheme.colorScheme.onSurface) }
        },
    )
}

@Composable
fun ComingSoonScreen(titleRes: Int, onBack: () -> Unit) {
    DetailScaffold(title = stringResource(titleRes), onBack = onBack) { padding ->
        Column(
            Modifier.fillMaxSize().padding(padding).padding(32.dp),
            verticalArrangement = Arrangement.Center,
            horizontalAlignment = Alignment.CenterHorizontally,
        ) {
            Icon(Icons.Rounded.AutoAwesome, null, Modifier.size(44.dp), tint = MaterialTheme.colorScheme.onSurfaceVariant)
            Spacer(Modifier.height(16.dp))
            Text(stringResource(R.string.common_coming_soon), style = MaterialTheme.typography.titleLarge)
            Spacer(Modifier.height(6.dp))
            Text(
                stringResource(R.string.common_coming_soon_desc),
                color = MaterialTheme.colorScheme.onSurfaceVariant,
                textAlign = androidx.compose.ui.text.style.TextAlign.Center,
            )
        }
    }
}
