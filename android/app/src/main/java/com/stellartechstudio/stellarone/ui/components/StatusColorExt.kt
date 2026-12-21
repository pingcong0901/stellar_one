package com.stellartechstudio.stellarone.ui.components

import androidx.compose.runtime.Composable
import androidx.compose.ui.graphics.Color
import com.stellartechstudio.stellarone.data.LeadTemperature
import com.stellartechstudio.stellarone.data.ProjectStatus
import com.stellartechstudio.stellarone.data.RequestStatus
import com.stellartechstudio.stellarone.ui.theme.LocalStatusColors

@Composable
fun RequestStatus.color(): Color = LocalStatusColors.current.let {
    when (this) {
        RequestStatus.NEW -> it.blue
        RequestStatus.QUOTING -> it.orange
        RequestStatus.APPROVED -> it.green
        RequestStatus.REJECTED -> it.red
    }
}

@Composable
fun ProjectStatus.color(): Color = LocalStatusColors.current.let {
    when (this) {
        ProjectStatus.IN_PROGRESS -> it.blue
        ProjectStatus.REVIEW -> it.orange
        ProjectStatus.COMPLETED -> it.green
    }
}

@Composable
fun LeadTemperature.color(): Color = LocalStatusColors.current.let {
    when (this) {
        LeadTemperature.HOT -> it.red
        LeadTemperature.WARM -> it.orange
        LeadTemperature.NEW -> it.blue
        LeadTemperature.CONVERTED -> it.green
        LeadTemperature.LOST -> androidx.compose.material3.MaterialTheme.colorScheme.onSurfaceVariant
    }
}
