package com.stellartechstudio.stellarone.ui.projects

import androidx.compose.foundation.Canvas
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.navigationBarsPadding
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.rounded.Chat
import androidx.compose.material.icons.rounded.Check
import androidx.compose.material.icons.rounded.Code
import androidx.compose.material.icons.rounded.Flag
import androidx.compose.material.icons.rounded.PlayCircleOutline
import androidx.compose.material.icons.rounded.Storage
import androidx.compose.material.icons.rounded.Tag
import androidx.compose.foundation.layout.Spacer
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.graphics.StrokeCap
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import com.stellartechstudio.stellarone.R
import com.stellartechstudio.stellarone.data.AppViewModel
import com.stellartechstudio.stellarone.data.Project
import com.stellartechstudio.stellarone.data.ProjectStage
import com.stellartechstudio.stellarone.data.ProjectStatus
import com.stellartechstudio.stellarone.data.Role
import com.stellartechstudio.stellarone.ui.components.AppCard
import com.stellartechstudio.stellarone.ui.components.DetailScaffold
import com.stellartechstudio.stellarone.ui.components.Format
import com.stellartechstudio.stellarone.ui.components.PrimaryButton
import com.stellartechstudio.stellarone.ui.components.SectionHeader
import com.stellartechstudio.stellarone.ui.components.StatusBadge
import com.stellartechstudio.stellarone.ui.components.color
import com.stellartechstudio.stellarone.ui.theme.Dimens

@Composable
fun ProjectDetailScreen(vm: AppViewModel, projectId: String, onBack: () -> Unit) {
    val project = vm.project(projectId)
    val context = androidx.compose.ui.platform.LocalContext.current
    DetailScaffold(
        title = project?.name.orEmpty(),
        onBack = onBack,
        bottomBar = {
            if (project != null && vm.currentRole != Role.ADMIN && project.status != ProjectStatus.COMPLETED) {
                PrimaryButton(
                    stringResource(R.string.projects_contact_pm),
                    onClick = { com.stellartechstudio.stellarone.ui.login.sendEmail(context, com.stellartechstudio.stellarone.data.Links.SUPPORT_EMAIL) },
                    icon = Icons.AutoMirrored.Rounded.Chat,
                    modifier = Modifier
                        .fillMaxWidth()
                        .navigationBarsPadding()
                        .padding(horizontal = Dimens.screenPadding, vertical = 12.dp),
                )
            }
        },
    ) { padding ->
        if (project == null) {
            Box(Modifier.fillMaxSize().padding(padding), contentAlignment = Alignment.Center) {
                Text(stringResource(R.string.projects_empty))
            }
            return@DetailScaffold
        }
        Column(
            Modifier
                .padding(padding)
                .verticalScroll(rememberScrollState())
                .padding(horizontal = Dimens.screenPadding, vertical = 8.dp),
            verticalArrangement = Arrangement.spacedBy(Dimens.sectionSpacing),
        ) {
            Header(project)
            Info(project, vm.currentRole)
            Build(project)
            Milestones(project)
        }
    }
}

@Composable
private fun Header(project: Project) {
    Row(verticalAlignment = Alignment.CenterVertically) {
        ProgressRing(project.progress)
        Column(Modifier.padding(start = 20.dp), verticalArrangement = Arrangement.spacedBy(8.dp)) {
            StatusBadge(stringResource(project.status.title), project.status.color())
            DateLine(Icons.Rounded.PlayCircleOutline, stringResource(R.string.projects_start, project.start?.let { Format.date(it) } ?: "—"))
            DateLine(Icons.Rounded.Flag, stringResource(R.string.projects_due, project.due?.let { Format.date(it) } ?: "—"))
        }
    }
}

@Composable
private fun DateLine(icon: ImageVector, text: String) {
    val muted = MaterialTheme.colorScheme.onSurfaceVariant
    Row(verticalAlignment = Alignment.CenterVertically) {
        Icon(icon, null, Modifier.size(16.dp), tint = muted)
        Spacer(Modifier.width(6.dp))
        Text(text, color = muted, style = MaterialTheme.typography.bodyMedium)
    }
}

/** Developer · version · size, shown above the milestones. */
@Composable
private fun Build(project: Project) {
    AppCard {
        Row(Modifier.fillMaxWidth()) {
            listOf(
                Triple(Icons.Rounded.Code, R.string.projects_developer, project.developer),
                Triple(Icons.Rounded.Tag, R.string.projects_version, project.version),
                Triple(Icons.Rounded.Storage, R.string.projects_size, project.size),
            ).forEach { (icon, label, value) ->
                Column(Modifier.weight(1f), horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.spacedBy(4.dp)) {
                    Icon(icon, null, Modifier.size(20.dp))
                    Text(stringResource(label), style = MaterialTheme.typography.labelSmall, color = MaterialTheme.colorScheme.onSurfaceVariant, maxLines = 1)
                    Text(value, style = MaterialTheme.typography.titleSmall, maxLines = 1, overflow = TextOverflow.Ellipsis, textAlign = TextAlign.Center)
                }
            }
        }
    }
}

@Composable
private fun ProgressRing(value: Float) {
    val track = MaterialTheme.colorScheme.surfaceContainer
    val ink = MaterialTheme.colorScheme.primary
    Box(Modifier.size(96.dp), contentAlignment = Alignment.Center) {
        Canvas(Modifier.fillMaxSize()) {
            val stroke = 10.dp.toPx()
            val inset = stroke / 2
            val arcSize = Size(size.width - stroke, size.height - stroke)
            drawArc(track, 0f, 360f, false, Offset(inset, inset), arcSize, style = Stroke(stroke))
            drawArc(ink, -90f, 360f * value, false, Offset(inset, inset), arcSize, style = Stroke(stroke, cap = StrokeCap.Round))
        }
        Text(Format.percent(value.toDouble()), style = MaterialTheme.typography.titleMedium)
    }
}

@Composable
private fun Info(project: Project, role: Role) {
    val rows = buildList {
        project.client?.let { add(R.string.projects_client to it) }
        add(R.string.projects_manager to (project.manager ?: project.developer))
        if (role != Role.CUSTOMER && project.agent != null) add(R.string.role_agent to project.agent)
        add(R.string.projects_value to Format.money(project.value))
        if (role == Role.AGENT) add(R.string.projects_commission to (project.commission?.let { Format.money(it) } ?: "—"))
    }
    AppCard(padding = 4.dp) {
        rows.forEachIndexed { index, (label, value) ->
            Row(Modifier.fillMaxWidth().padding(14.dp)) {
                Text(stringResource(label), color = MaterialTheme.colorScheme.onSurfaceVariant, modifier = Modifier.weight(1f))
                Text(value, fontWeight = FontWeight.Medium)
            }
            if (index < rows.lastIndex) HorizontalDivider(color = MaterialTheme.colorScheme.outlineVariant)
        }
    }
}

@Composable
private fun Milestones(project: Project) {
    val scheme = MaterialTheme.colorScheme
    Column(verticalArrangement = Arrangement.spacedBy(14.dp)) {
        SectionHeader(stringResource(R.string.projects_milestones))
        AppCard {
            ProjectStage.entries.forEach { stage ->
                val done = stage.ordinal < project.stage.ordinal || project.status == ProjectStatus.COMPLETED
                val current = stage == project.stage && project.status != ProjectStatus.COMPLETED
                Row {
                    Column(horizontalAlignment = Alignment.CenterHorizontally) {
                        Box(
                            Modifier
                                .size(28.dp)
                                .clip(CircleShape)
                                .background(if (done || current) scheme.primary else scheme.background)
                                .border(if (done || current) 0.dp else 1.dp, scheme.outline, CircleShape),
                            contentAlignment = Alignment.Center,
                        ) {
                            when {
                                done -> Icon(Icons.Rounded.Check, null, Modifier.size(16.dp), tint = scheme.onPrimary)
                                current -> Box(Modifier.size(8.dp).clip(CircleShape).background(scheme.onPrimary))
                            }
                        }
                        if (stage != ProjectStage.entries.last()) {
                            Box(Modifier.width(2.dp).height(28.dp).background(if (done) scheme.primary else scheme.outlineVariant))
                        }
                    }
                    Text(
                        stringResource(stage.title),
                        fontWeight = if (current) FontWeight.SemiBold else FontWeight.Normal,
                        color = if (done || current) scheme.onSurface else scheme.onSurfaceVariant,
                        modifier = Modifier.padding(start = 14.dp, top = 4.dp),
                    )
                }
            }
        }
    }
}
