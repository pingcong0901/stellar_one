package com.stellartechstudio.stellarone.ui.custom

import androidx.compose.animation.AnimatedVisibility
import androidx.compose.animation.fadeIn
import androidx.compose.animation.slideInVertically
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.horizontalScroll
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.imePadding
import androidx.compose.foundation.layout.navigationBarsPadding
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.lazy.rememberLazyListState
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.rounded.ArrowForward
import androidx.compose.material.icons.automirrored.rounded.KeyboardArrowRight
import androidx.compose.material.icons.rounded.ArrowUpward
import androidx.compose.material.icons.rounded.AutoAwesome
import androidx.compose.material.icons.rounded.CheckCircle
import androidx.compose.material.icons.rounded.EditNote
import androidx.compose.material.icons.rounded.ErrorOutline
import androidx.compose.material.icons.rounded.RadioButtonUnchecked
import androidx.compose.material.icons.rounded.Info
import androidx.compose.material.icons.rounded.Refresh
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.material3.TextField
import androidx.compose.material3.TextFieldDefaults
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateListOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.hapticfeedback.HapticFeedbackType
import androidx.compose.ui.platform.LocalConfiguration
import androidx.compose.ui.platform.LocalHapticFeedback
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import com.stellartechstudio.stellarone.R
import com.stellartechstudio.stellarone.data.AIAdvisor
import com.stellartechstudio.stellarone.data.AIBrief
import com.stellartechstudio.stellarone.data.AppViewModel
import com.stellartechstudio.stellarone.ui.components.CircleIconButton
import com.stellartechstudio.stellarone.ui.components.DetailScaffold
import com.stellartechstudio.stellarone.ui.components.PrimaryButton
import com.stellartechstudio.stellarone.ui.components.SecondaryButton
import com.stellartechstudio.stellarone.ui.theme.Dimens
import kotlinx.coroutines.launch

/** Entry card on the Custom page. */
@Composable
fun AIAdvisorEntry(onClick: () -> Unit) {
    val scheme = MaterialTheme.colorScheme
    Row(
        Modifier
            .fillMaxWidth()
            .clip(RoundedCornerShape(Dimens.cardRadius))
            .background(scheme.surfaceContainer)
            .clickable(onClick = onClick)
            .padding(16.dp),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        Row(Modifier.size(44.dp).clip(CircleShape).background(scheme.primary), horizontalArrangement = Arrangement.Center, verticalAlignment = Alignment.CenterVertically) {
            Icon(Icons.Rounded.AutoAwesome, null, Modifier.size(22.dp), tint = scheme.onPrimary)
        }
        Column(Modifier.weight(1f).padding(horizontal = 14.dp), verticalArrangement = Arrangement.spacedBy(2.dp)) {
            Text(stringResource(R.string.ai_entry_title), style = MaterialTheme.typography.titleSmall)
            Text(stringResource(R.string.ai_entry_desc), style = MaterialTheme.typography.bodySmall, color = scheme.onSurfaceVariant)
        }
        Icon(Icons.AutoMirrored.Rounded.KeyboardArrowRight, null, tint = scheme.onSurfaceVariant)
    }
}

/** Chat with the AI advisor; once it has a brief, one tap fills the request form. */
@Composable
fun AIAdvisorScreen(vm: AppViewModel, onBack: () -> Unit) {
    val greeting = stringResource(R.string.ai_greeting)
    val turns = remember { mutableStateListOf(AIAdvisor.Turn(fromUser = false, text = greeting)) }
    var brief by remember { mutableStateOf<AIBrief?>(null) }
    var ready by remember { mutableStateOf(false) }
    var input by remember { mutableStateOf("") }
    var loading by remember { mutableStateOf(false) }
    var error by remember { mutableStateOf<Int?>(null) }
    var consultationId by remember { mutableStateOf<String?>(null) }
    val scope = rememberCoroutineScope()
    val listState = rememberLazyListState()
    val haptics = LocalHapticFeedback.current
    val locale = com.stellartechstudio.stellarone.data.currentLanguage()
    val starters = listOf(R.string.ai_starter1, R.string.ai_starter2, R.string.ai_starter3).map { stringResource(it) }

    fun send(raw: String) {
        val text = raw.trim()
        if (text.isEmpty() || loading) return
        turns += AIAdvisor.Turn(fromUser = true, text = text)
        input = ""
        error = null
        loading = true
        haptics.performHapticFeedback(HapticFeedbackType.TextHandleMove)
        scope.launch {
            try {
                val reply = AIAdvisor.send(vm.api, turns.toList(), locale, consultationId)
                consultationId = reply.consultationId ?: consultationId
                turns += AIAdvisor.Turn(fromUser = false, text = reply.reply)
                brief = reply.brief
                ready = reply.ready
            } catch (e: AIAdvisor.Error) {
                // Put the message back so it can be resent.
                if (turns.lastOrNull()?.fromUser == true) turns.removeAt(turns.lastIndex)
                input = text
                error = if (e is AIAdvisor.Error.NotConfigured) R.string.ai_unavailable else R.string.ai_error
            } finally {
                loading = false
            }
        }
    }

    LaunchedEffect(turns.size, loading, ready) {
        val last = listState.layoutInfo.totalItemsCount - 1
        if (last >= 0) listState.animateScrollToItem(last)
    }

    DetailScaffold(
        title = stringResource(R.string.ai_title),
        onBack = onBack,
        actions = {
            CircleIconButton(
                Icons.Rounded.Refresh,
                stringResource(R.string.ai_restart),
                {
                    turns.clear(); turns += AIAdvisor.Turn(fromUser = false, text = greeting)
                    brief = null; ready = false; error = null; input = ""; consultationId = null
                },
                size = 40.dp,
                modifier = Modifier.padding(end = 8.dp),
            )
        },
        bottomBar = {
            InputBar(input, { input = it }, enabled = !loading, onSend = { send(input) })
        },
    ) { padding ->
        LazyColumn(
            state = listState,
            contentPadding = PaddingValues(
                start = Dimens.screenPadding,
                end = Dimens.screenPadding,
                top = padding.calculateTopPadding() + 8.dp,
                bottom = padding.calculateBottomPadding() + 16.dp,
            ),
            verticalArrangement = Arrangement.spacedBy(12.dp),
        ) {
            // Third-party AI notice, always visible at the top of the conversation.
            item(key = "disclaimer") {
                Row(
                    Modifier
                        .fillMaxWidth()
                        .clip(RoundedCornerShape(16.dp))
                        .background(MaterialTheme.colorScheme.surfaceContainer)
                        .padding(12.dp),
                    verticalAlignment = Alignment.Top,
                ) {
                    Icon(Icons.Rounded.Info, null, Modifier.size(16.dp), tint = MaterialTheme.colorScheme.onSurfaceVariant)
                    Spacer(Modifier.size(8.dp))
                    Text(stringResource(R.string.ai_disclaimer), style = MaterialTheme.typography.bodySmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
                }
            }
            items(turns, key = { it.id }) { Bubble(it) }
            if (turns.size == 1) {
                item {
                    Column(Modifier.fillMaxWidth(), horizontalAlignment = Alignment.End, verticalArrangement = Arrangement.spacedBy(8.dp)) {
                        starters.forEach { SecondaryButton(it, onClick = { send(it) }, compact = true) }
                    }
                }
            }
            if (loading) {
                item {
                    Row(verticalAlignment = Alignment.CenterVertically) {
                        CircularProgressIndicator(Modifier.size(16.dp), strokeWidth = 2.dp, color = MaterialTheme.colorScheme.onSurfaceVariant)
                        Spacer(Modifier.size(8.dp))
                        Text(stringResource(R.string.ai_thinking), style = MaterialTheme.typography.bodySmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
                    }
                }
            }
            error?.let { message ->
                item {
                    Row(verticalAlignment = Alignment.CenterVertically) {
                        Icon(Icons.Rounded.ErrorOutline, null, Modifier.size(16.dp), tint = MaterialTheme.colorScheme.error)
                        Spacer(Modifier.size(6.dp))
                        Text(stringResource(message), style = MaterialTheme.typography.bodySmall, color = MaterialTheme.colorScheme.error)
                    }
                }
            }
            val current = brief
            if (ready && current != null) {
                item(key = "brief") {
                    AnimatedVisibility(visible = true, enter = fadeIn() + slideInVertically { it / 3 }) {
                        BriefCard(current) {
                            vm.customDraft = current
                            vm.customDraftConsultation = consultationId
                            onBack()
                        }
                    }
                }
            }
        }
    }
}

@Composable
private fun Bubble(turn: AIAdvisor.Turn) {
    val scheme = MaterialTheme.colorScheme
    Row(Modifier.fillMaxWidth(), horizontalArrangement = if (turn.fromUser) Arrangement.End else Arrangement.Start) {
        Text(
            turn.text,
            style = MaterialTheme.typography.bodyLarge,
            color = if (turn.fromUser) scheme.onPrimary else scheme.onSurface,
            modifier = Modifier
                .padding(start = if (turn.fromUser) 48.dp else 0.dp, end = if (turn.fromUser) 0.dp else 48.dp)
                .clip(RoundedCornerShape(20.dp))
                .background(if (turn.fromUser) scheme.primary else scheme.surfaceContainer)
                .padding(horizontal = 16.dp, vertical = 11.dp),
        )
    }
}

@Composable
private fun InputBar(value: String, onValueChange: (String) -> Unit, enabled: Boolean, onSend: () -> Unit) {
    val scheme = MaterialTheme.colorScheme
    Row(
        Modifier
            .fillMaxWidth()
            .background(scheme.background)
            .navigationBarsPadding()
            .imePadding()
            .padding(horizontal = Dimens.screenPadding, vertical = 10.dp),
        verticalAlignment = Alignment.Bottom,
        horizontalArrangement = Arrangement.spacedBy(10.dp),
    ) {
        TextField(
            value = value,
            onValueChange = onValueChange,
            placeholder = { Text(stringResource(R.string.ai_placeholder)) },
            maxLines = 5,
            shape = RoundedCornerShape(26.dp),
            colors = TextFieldDefaults.colors(
                focusedContainerColor = scheme.surfaceContainer,
                unfocusedContainerColor = scheme.surfaceContainer,
                focusedIndicatorColor = Color.Transparent,
                unfocusedIndicatorColor = Color.Transparent,
                cursorColor = scheme.primary,
            ),
            modifier = Modifier.weight(1f),
        )
        CircleIconButton(
            Icons.Rounded.ArrowUpward,
            stringResource(R.string.ai_send),
            { if (enabled && value.isNotBlank()) onSend() },
            size = 52.dp,
            filled = true,
        )
    }
}

@Composable
private fun BriefCard(brief: AIBrief, onApply: () -> Unit) {
    val scheme = MaterialTheme.colorScheme
    Column(
        Modifier
            .fillMaxWidth()
            .clip(RoundedCornerShape(Dimens.cardRadius))
            .background(scheme.surfaceContainer)
            .padding(18.dp),
        verticalArrangement = Arrangement.spacedBy(14.dp),
    ) {
        Row(verticalAlignment = Alignment.CenterVertically) {
            Icon(Icons.Rounded.AutoAwesome, null, Modifier.size(14.dp), tint = scheme.onSurfaceVariant)
            Spacer(Modifier.size(6.dp))
            Text(stringResource(R.string.ai_brief), style = MaterialTheme.typography.labelMedium, color = scheme.onSurfaceVariant)
        }
        Text(brief.title, style = MaterialTheme.typography.titleMedium)
        Row(Modifier.horizontalScroll(rememberScrollState()), horizontalArrangement = Arrangement.spacedBy(6.dp)) {
            Tag(stringResource(brief.service.title))
            Tag(brief.budget)
            Tag(stringResource(brief.timeline.title))
        }
        Column(verticalArrangement = Arrangement.spacedBy(8.dp)) {
            brief.features.forEach { feature ->
                Row(verticalAlignment = Alignment.CenterVertically) {
                    Icon(
                        if (feature.must) Icons.Rounded.CheckCircle else Icons.Rounded.RadioButtonUnchecked,
                        null,
                        Modifier.size(18.dp),
                        tint = if (feature.must) scheme.onSurface else scheme.onSurfaceVariant,
                    )
                    Text(feature.name, Modifier.weight(1f).padding(horizontal = 10.dp), style = MaterialTheme.typography.bodyMedium)
                    Text(
                        stringResource(if (feature.must) R.string.ai_must else R.string.ai_nice),
                        style = MaterialTheme.typography.labelSmall,
                        color = scheme.onSurfaceVariant,
                    )
                }
            }
        }
        Text(brief.summary, style = MaterialTheme.typography.bodySmall, color = scheme.onSurfaceVariant)
        PrimaryButton(stringResource(R.string.ai_apply), onClick = onApply, icon = Icons.Rounded.EditNote, modifier = Modifier.fillMaxWidth())
        Text(
            stringResource(R.string.ai_disclaimer),
            style = MaterialTheme.typography.labelSmall,
            color = scheme.onSurfaceVariant,
            textAlign = TextAlign.Center,
            modifier = Modifier.fillMaxWidth(),
        )
    }
}

@Composable
private fun Tag(text: String) {
    Text(
        text,
        style = MaterialTheme.typography.labelMedium,
        fontWeight = FontWeight.SemiBold,
        modifier = Modifier
            .clip(CircleShape)
            .background(MaterialTheme.colorScheme.surfaceContainerHighest)
            .padding(horizontal = 10.dp, vertical = 5.dp),
    )
}
