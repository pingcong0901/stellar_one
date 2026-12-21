package com.stellartechstudio.stellarone.ui.login

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.imePadding
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.safeDrawingPadding
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.text.KeyboardActions
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.material3.TextField
import androidx.compose.material3.TextFieldDefaults
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalFocusManager
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.text.input.ImeAction
import androidx.compose.ui.text.input.KeyboardType
import androidx.compose.ui.text.input.PasswordVisualTransformation
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import com.stellartechstudio.stellarone.R
import com.stellartechstudio.stellarone.data.AppViewModel
import com.stellartechstudio.stellarone.data.Links
import kotlinx.coroutines.launch
import com.stellartechstudio.stellarone.ui.components.BrandMark
import com.stellartechstudio.stellarone.ui.components.PrimaryButton

@Composable
fun LoginScreen(vm: AppViewModel) {
    var signUp by rememberSaveable { mutableStateOf(false) }
    var name by rememberSaveable { mutableStateOf("") }
    var email by rememberSaveable { mutableStateOf("") }
    var password by rememberSaveable { mutableStateOf("") }
    var busy by remember { mutableStateOf(false) }
    var message by remember { mutableStateOf<Int?>(null) }
    var isError by remember { mutableStateOf(false) }
    val focus = LocalFocusManager.current
    val scope = rememberCoroutineScope()
    val context = LocalContext.current

    val emailValid = android.util.Patterns.EMAIL_ADDRESS.matcher(email.trim()).matches()
    val canSubmit = !busy && emailValid && password.length >= (if (signUp) 8 else 1) && (!signUp || name.isNotBlank())

    fun submit() {
        if (!canSubmit) return
        focus.clearFocus()
        busy = true
        message = null
        scope.launch {
            val result = if (signUp) vm.signUp(name, email, password) else vm.signIn(email, password)
            busy = false
            when (result) {
                AppViewModel.AuthResult.SignedIn -> Unit
                AppViewModel.AuthResult.ConfirmEmail -> {
                    isError = false
                    message = R.string.login_check_email
                    signUp = false
                    password = ""
                }
                is AppViewModel.AuthResult.Failed -> {
                    isError = true
                    message = authMessage(result.code)
                }
            }
        }
    }

    Column(
        Modifier
            .fillMaxSize()
            .safeDrawingPadding()
            .imePadding()
            .verticalScroll(rememberScrollState())
            .padding(horizontal = 24.dp),
        verticalArrangement = Arrangement.spacedBy(28.dp),
    ) {
        Spacer(Modifier.height(32.dp))
        BrandMark(64.dp)

        Text(stringResource(R.string.login_title), style = MaterialTheme.typography.headlineLarge)

        Column(verticalArrangement = Arrangement.spacedBy(12.dp)) {
            if (signUp) {
                CapsuleField(
                    value = name,
                    onValueChange = { name = it.take(100) },
                    placeholder = stringResource(R.string.login_name),
                    keyboardOptions = KeyboardOptions(imeAction = ImeAction.Next),
                )
            }
            CapsuleField(
                value = email,
                onValueChange = { email = it },
                placeholder = stringResource(R.string.login_email),
                keyboardOptions = KeyboardOptions(keyboardType = KeyboardType.Email, imeAction = ImeAction.Next),
            )
            CapsuleField(
                value = password,
                onValueChange = { password = it },
                placeholder = stringResource(R.string.login_password),
                keyboardOptions = KeyboardOptions(keyboardType = KeyboardType.Password, imeAction = ImeAction.Go),
                keyboardActions = KeyboardActions(onGo = { submit() }),
                password = true,
            )
            if (signUp) {
                Text(
                    stringResource(R.string.password_rule),
                    style = MaterialTheme.typography.bodySmall,
                    color = MaterialTheme.colorScheme.onSurfaceVariant,
                    modifier = Modifier.padding(horizontal = 16.dp),
                )
            }
            message?.let {
                Text(
                    stringResource(it),
                    style = MaterialTheme.typography.bodySmall,
                    color = if (isError) MaterialTheme.colorScheme.error else MaterialTheme.colorScheme.onSurfaceVariant,
                    modifier = Modifier.padding(horizontal = 16.dp),
                )
            }
        }

        Column(verticalArrangement = Arrangement.spacedBy(8.dp)) {
            PrimaryButton(
                stringResource(if (signUp) R.string.login_signup else R.string.login_signin),
                onClick = ::submit,
                enabled = canSubmit,
                modifier = Modifier.fillMaxWidth(),
            )
            TextButton(onClick = { signUp = !signUp; message = null }, modifier = Modifier.fillMaxWidth()) {
                Text(stringResource(if (signUp) R.string.login_have_account else R.string.login_no_account))
            }
            if (!signUp) {
                TextButton(
                    onClick = {
                        if (!emailValid) {
                            isError = true
                            message = R.string.login_email
                            return@TextButton
                        }
                        scope.launch {
                            val ok = vm.recoverPassword(email)
                            isError = !ok
                            message = if (ok) R.string.login_reset_sent else R.string.common_network
                        }
                    },
                    modifier = Modifier.fillMaxWidth(),
                ) {
                    Text(stringResource(R.string.login_forgot), color = MaterialTheme.colorScheme.onSurfaceVariant)
                }
            }
        }

        Column(horizontalAlignment = Alignment.CenterHorizontally, modifier = Modifier.fillMaxWidth()) {
            Text(
                stringResource(R.string.login_agree),
                style = MaterialTheme.typography.bodySmall,
                color = MaterialTheme.colorScheme.onSurfaceVariant,
                textAlign = TextAlign.Center,
            )
            Row {
                TextButton(onClick = { openUrl(context, Links.TERMS) }) { Text(stringResource(R.string.me_terms), style = MaterialTheme.typography.bodySmall) }
                TextButton(onClick = { openUrl(context, Links.PRIVACY) }) { Text(stringResource(R.string.me_privacy), style = MaterialTheme.typography.bodySmall) }
            }
        }

        Text(
            stringResource(R.string.app_tagline),
            style = MaterialTheme.typography.bodySmall,
            color = MaterialTheme.colorScheme.onSurfaceVariant.copy(alpha = 0.7f),
            textAlign = TextAlign.Center,
            modifier = Modifier.fillMaxWidth().padding(bottom = 24.dp),
        )
    }
}

private fun authMessage(code: String?): Int = when (code) {
    "invalid_credentials", "invalid_grant" -> R.string.login_invalid
    "email_not_confirmed" -> R.string.login_unconfirmed
    "user_already_exists", "email_exists" -> R.string.login_exists
    "weak_password" -> R.string.password_rule
    "network" -> R.string.common_network
    else -> R.string.common_error
}

/** Opens an https link in the browser. */
fun openUrl(context: android.content.Context, url: String) {
    runCatching {
        context.startActivity(android.content.Intent(android.content.Intent.ACTION_VIEW, android.net.Uri.parse(url)))
    }
}

/** Opens the mail app addressed to [email]. */
fun sendEmail(context: android.content.Context, email: String) {
    runCatching {
        context.startActivity(android.content.Intent(android.content.Intent.ACTION_SENDTO, android.net.Uri.parse("mailto:$email")))
    }
}

/** Single-line capsule text field without underline. */
@Composable
fun CapsuleField(
    value: String,
    onValueChange: (String) -> Unit,
    placeholder: String,
    modifier: Modifier = Modifier,
    keyboardOptions: KeyboardOptions = KeyboardOptions.Default,
    keyboardActions: KeyboardActions = KeyboardActions.Default,
    password: Boolean = false,
) {
    TextField(
        value = value,
        onValueChange = onValueChange,
        placeholder = { Text(placeholder) },
        singleLine = true,
        shape = CircleShape,
        keyboardOptions = keyboardOptions,
        keyboardActions = keyboardActions,
        visualTransformation = if (password) PasswordVisualTransformation() else androidx.compose.ui.text.input.VisualTransformation.None,
        colors = TextFieldDefaults.colors(
            focusedContainerColor = MaterialTheme.colorScheme.surfaceContainer,
            unfocusedContainerColor = MaterialTheme.colorScheme.surfaceContainer,
            focusedIndicatorColor = Color.Transparent,
            unfocusedIndicatorColor = Color.Transparent,
            cursorColor = MaterialTheme.colorScheme.primary,
        ),
        modifier = modifier.fillMaxWidth().height(56.dp),
    )
}
