package com.stellartechstudio.stellarone.ui.projects

import androidx.compose.animation.core.Animatable
import androidx.compose.animation.core.FastOutSlowInEasing
import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.animation.core.tween
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.Build
import androidx.compose.material.icons.rounded.CalendarToday
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.drawBehind
import androidx.compose.ui.draw.scale
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.LocalInspectionMode
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import com.stellartechstudio.stellarone.R
import com.stellartechstudio.stellarone.data.Project
import com.stellartechstudio.stellarone.data.ProjectStatus
import com.stellartechstudio.stellarone.ui.components.Format
import com.stellartechstudio.stellarone.ui.components.StatusBadge
import com.stellartechstudio.stellarone.ui.components.color
import com.stellartechstudio.stellarone.ui.theme.Dimens

/**
 * Project card whose background fill width shows progress. The fill glides
 * forward to the current progress; completed projects get a subtle lift.
 */
@Composable
fun ProjectProgressCard(project: Project, modifier: Modifier = Modifier, onClick: () -> Unit) {
    val target = project.progress.coerceIn(0f, 1f)
    val done = project.status == ProjectStatus.COMPLETED
    val preview = LocalInspectionMode.current
    val shown = remember { Animatable(if (preview) target else 0f) }
    var lifted by remember { mutableStateOf(preview && done) }

    LaunchedEffect(target, done) {
        shown.animateTo(target, tween(1100, easing = FastOutSlowInEasing))
        lifted = done
    }
    val lift by animateFloatAsState(if (lifted) 1f else 0f, tween(450), label = "lift")

    val scheme = MaterialTheme.colorScheme
    val shape = RoundedCornerShape(Dimens.cardRadius)
    val fill = scheme.onSurface.copy(alpha = 0.08f)

    Box(
        modifier
            .fillMaxWidth()
            .scale(1f + 0.005f * lift)
            .clip(shape)
            .background(scheme.surfaceContainer)
            .drawBehind {
                // Progress fill: its width is the completion fraction.
                drawRect(fill, size = Size(size.width * shown.value, size.height))
                // Completed: a soft white wash lightens the whole card in light and dark.
                if (lift > 0f) drawRect(Color.White.copy(alpha = 0.10f * lift))
            }
            .border(1.dp, scheme.onSurface.copy(alpha = 0.12f * lift), shape)
            .clickable(onClick = onClick),
    ) {
        Column(Modifier.padding(16.dp), verticalArrangement = Arrangement.spacedBy(12.dp)) {
            Row(verticalAlignment = Alignment.Top) {
                Text(project.name, style = MaterialTheme.typography.titleMedium, modifier = Modifier.weight(1f))
                Spacer(Modifier.width(8.dp))
                StatusBadge(stringResource(project.status.title), project.status.color())
            }
            Row(horizontalArrangement = Arrangement.spacedBy(16.dp)) {
                Person(stringResource(R.string.projects_manager), project.manager ?: project.developer)
                project.agent?.let { Person(stringResource(R.string.role_agent), it) }
            }
            Row(verticalAlignment = Alignment.CenterVertically) {
                val small = MaterialTheme.typography.labelMedium
                Icon(Icons.Rounded.Build, null, Modifier.size(14.dp))
                Spacer(Modifier.width(6.dp))
                Text(stringResource(project.stage.title), style = small, fontWeight = FontWeight.SemiBold)
                Spacer(Modifier.width(6.dp))
                Text(Format.percent(project.progress.toDouble()), style = small, color = scheme.onSurfaceVariant)
                Spacer(Modifier.weight(1f))
                Icon(Icons.Rounded.CalendarToday, null, Modifier.size(14.dp), tint = scheme.onSurfaceVariant)
                Spacer(Modifier.width(6.dp))
                Text(stringResource(R.string.projects_due, project.due?.let { Format.date(it) } ?: "—"), style = small, color = scheme.onSurfaceVariant)
            }
        }
    }
}

@Composable
private fun Person(title: String, name: String) {
    Column {
        Text(title, style = MaterialTheme.typography.labelSmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
        Text(name, style = MaterialTheme.typography.bodyMedium, fontWeight = FontWeight.Medium)
    }
}
