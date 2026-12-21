package com.stellartechstudio.stellarone.ui.me

import android.util.Patterns
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.PickVisualMediaRequest
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.rounded.KeyboardArrowRight
import androidx.compose.material.icons.rounded.CameraAlt
import androidx.compose.material.icons.rounded.Lock
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.SnackbarHost
import androidx.compose.material3.SnackbarHostState
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.platform.LocalFocusManager
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.text.input.KeyboardType
import androidx.compose.ui.unit.dp
import androidx.navigation.NavHostController
import com.stellartechstudio.stellarone.R
import com.stellartechstudio.stellarone.data.AppViewModel
import com.stellartechstudio.stellarone.data.UserProfile
import com.stellartechstudio.stellarone.ui.Routes
import com.stellartechstudio.stellarone.ui.components.Avatar
import com.stellartechstudio.stellarone.ui.components.DetailScaffold
import com.stellartechstudio.stellarone.ui.components.PrimaryButton
import com.stellartechstudio.stellarone.ui.components.SecondaryButton
import com.stellartechstudio.stellarone.ui.login.CapsuleField
import com.stellartechstudio.stellarone.ui.theme.Dimens
import kotlinx.coroutines.launch

/** Profile: photo (system photo picker), name, email, phone and password. */
@Composable
fun ProfileScreen(vm: AppViewModel, nav: NavHostController, onBack: () -> Unit) {
    var name by rememberSaveable { mutableStateOf(vm.profile.name) }
    var email by rememberSaveable { mutableStateOf(vm.profile.email) }
    var phone by rememberSaveable { mutableStateOf(vm.profile.phone) }
    val draft = UserProfile(name.trim(), email.trim(), phone.trim())
    val valid = draft.name.isNotEmpty() && Patterns.EMAIL_ADDRESS.matcher(draft.email).matches()
    val changed = draft != vm.profile

    val snackbar = remember { SnackbarHostState() }
    val scope = rememberCoroutineScope()
    val focus = LocalFocusManager.current
    val savedText = stringResource(R.string.profile_saved)
    val confirmText = stringResource(R.string.profile_email_confirm)
    val errorText = stringResource(R.string.common_error)
    var saving by remember { mutableStateOf(false) }
    val picker = rememberLauncherForActivityResult(ActivityResultContracts.PickVisualMedia()) { uri ->
        if (uri != null) vm.setAvatar(uri)
    }

    DetailScaffold(
        title = stringResource(R.string.profile_title),
        onBack = onBack,
        actions = {
            SecondaryButton(
                stringResource(R.string.common_save),
                onClick = {
                    focus.clearFocus()
                    saving = true
                    scope.launch {
                        val message = when (vm.saveProfile(draft)) {
                            AppViewModel.ProfileResult.Saved -> savedText
                            AppViewModel.ProfileResult.EmailConfirmationSent -> confirmText
                            AppViewModel.ProfileResult.Failed -> errorText
                        }
                        saving = false
                        snackbar.showSnackbar(message)
                    }
                },
                enabled = changed && valid && !saving,
                compact = true,
                modifier = Modifier.padding(end = 8.dp),
            )
        },
    ) { padding ->
        Box(Modifier.padding(padding)) {
            Column(
                Modifier
                    .verticalScroll(rememberScrollState())
                    .padding(horizontal = Dimens.screenPadding, vertical = 12.dp),
                verticalArrangement = Arrangement.spacedBy(20.dp),
            ) {
                Column(Modifier.fillMaxWidth(), horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.spacedBy(12.dp)) {
                    Box(contentAlignment = Alignment.BottomEnd) {
                        Avatar(vm.profile.name, size = 104.dp, image = vm.avatar)
                        Box(
                            Modifier
                                .size(34.dp)
                                .clip(CircleShape)
                                .background(MaterialTheme.colorScheme.primary)
                                .clickable { picker.launch(PickVisualMediaRequest(ActivityResultContracts.PickVisualMedia.ImageOnly)) },
                            contentAlignment = Alignment.Center,
                        ) {
                            Icon(Icons.Rounded.CameraAlt, null, Modifier.size(18.dp), tint = MaterialTheme.colorScheme.onPrimary)
                        }
                    }
                    SecondaryButton(
                        stringResource(R.string.profile_change_avatar),
                        onClick = { picker.launch(PickVisualMediaRequest(ActivityResultContracts.PickVisualMedia.ImageOnly)) },
                        compact = true,
                    )
                }
                Labeled(stringResource(R.string.profile_name)) {
                    CapsuleField(name, { name = it }, stringResource(R.string.profile_name))
                }
                Labeled(stringResource(R.string.profile_email)) {
                    CapsuleField(email, { email = it }, "name@example.com", keyboardOptions = KeyboardOptions(keyboardType = KeyboardType.Email))
                }
                Labeled(stringResource(R.string.profile_phone)) {
                    CapsuleField(phone, { phone = it }, "+60", keyboardOptions = KeyboardOptions(keyboardType = KeyboardType.Phone))
                }
                Row(
                    Modifier
                        .fillMaxWidth()
                        .clip(RoundedCornerShape(Dimens.cardRadius))
                        .background(MaterialTheme.colorScheme.surfaceContainer)
                        .clickable { nav.navigate(Routes.PASSWORD) }
                        .padding(horizontal = 16.dp, vertical = 14.dp),
                    verticalAlignment = Alignment.CenterVertically,
                ) {
                    Box(Modifier.size(30.dp).clip(CircleShape).background(MaterialTheme.colorScheme.primary), contentAlignment = Alignment.Center) {
                        Icon(Icons.Rounded.Lock, null, Modifier.size(16.dp), tint = MaterialTheme.colorScheme.onPrimary)
                    }
                    Text(stringResource(R.string.profile_change_password), Modifier.weight(1f).padding(start = 16.dp), style = MaterialTheme.typography.bodyLarge)
                    Icon(Icons.AutoMirrored.Rounded.KeyboardArrowRight, null, tint = MaterialTheme.colorScheme.onSurfaceVariant)
                }
            }
            SnackbarHost(snackbar, Modifier.align(Alignment.BottomCenter))
        }
    }
}

@Composable
fun ChangePasswordScreen(vm: AppViewModel, onBack: () -> Unit) {
    var current by rememberSaveable { mutableStateOf("") }
    var new by rememberSaveable { mutableStateOf("") }
    var confirm by rememberSaveable { mutableStateOf("") }
    var error by remember { mutableStateOf<AppViewModel.PasswordError?>(null) }
    var done by remember { mutableStateOf(false) }
    var busy by remember { mutableStateOf(false) }
    val scope = rememberCoroutineScope()

    DetailScaffold(title = stringResource(R.string.profile_change_password), onBack = onBack) { padding ->
        Column(
            Modifier
                .padding(padding)
                .verticalScroll(rememberScrollState())
                .padding(horizontal = Dimens.screenPadding, vertical = 12.dp),
            verticalArrangement = Arrangement.spacedBy(14.dp),
        ) {
            CapsuleField(current, { current = it }, stringResource(R.string.password_current), password = true)
            CapsuleField(new, { new = it; error = null }, stringResource(R.string.password_new), password = true)
            CapsuleField(confirm, { confirm = it; error = null }, stringResource(R.string.password_confirm), password = true)
            Text(
                stringResource(
                    when (error) {
                        AppViewModel.PasswordError.MISMATCH -> R.string.password_mismatch
                        AppViewModel.PasswordError.WRONG_CURRENT -> R.string.password_wrong_current
                        AppViewModel.PasswordError.FAILED -> R.string.common_error
                        else -> R.string.password_rule
                    },
                ),
                style = MaterialTheme.typography.bodySmall,
                color = if (error != null) MaterialTheme.colorScheme.error else MaterialTheme.colorScheme.onSurfaceVariant,
                modifier = Modifier.padding(horizontal = 16.dp),
            )
            Spacer(Modifier.width(0.dp))
            PrimaryButton(
                stringResource(R.string.common_save),
                onClick = {
                    busy = true
                    scope.launch {
                        error = vm.changePassword(current, new, confirm)
                        done = error == null
                        busy = false
                    }
                },
                enabled = !busy && current.isNotEmpty() && new.isNotEmpty() && confirm.isNotEmpty(),
                modifier = Modifier.fillMaxWidth(),
            )
        }
    }

    if (done) {
        AlertDialog(
            onDismissRequest = onBack,
            containerColor = MaterialTheme.colorScheme.background,
            title = { Text(stringResource(R.string.password_updated)) },
            confirmButton = {
                TextButton(onClick = onBack) { Text(stringResource(R.string.common_done), color = MaterialTheme.colorScheme.onSurface) }
            },
        )
    }
}

@Composable
private fun Labeled(label: String, content: @Composable () -> Unit) {
    Column(verticalArrangement = Arrangement.spacedBy(8.dp)) {
        Text(label, style = MaterialTheme.typography.labelLarge, color = MaterialTheme.colorScheme.onSurfaceVariant, modifier = Modifier.padding(horizontal = 16.dp))
        content()
    }
}
