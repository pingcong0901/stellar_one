package com.stellartechstudio.stellarone.ui.projects

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.LazyRow
import androidx.compose.foundation.lazy.items
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.unit.dp
import androidx.navigation.NavHostController
import com.stellartechstudio.stellarone.R
import com.stellartechstudio.stellarone.data.AppViewModel
import com.stellartechstudio.stellarone.data.ProjectStatus
import com.stellartechstudio.stellarone.data.Role
import com.stellartechstudio.stellarone.ui.Routes
import com.stellartechstudio.stellarone.ui.components.AppCard
import com.stellartechstudio.stellarone.ui.components.Chip
import com.stellartechstudio.stellarone.ui.components.Format
import com.stellartechstudio.stellarone.ui.components.TabScaffold
import com.stellartechstudio.stellarone.ui.home.ProjectSummaryCard
import com.stellartechstudio.stellarone.ui.theme.Dimens

@Composable
fun ProjectsScreen(vm: AppViewModel, nav: NavHostController) {
    var filter by rememberSaveable { mutableStateOf<ProjectStatus?>(null) }
    val items = vm.visibleProjects.filter { filter == null || it.status == filter }

    TabScaffold(title = stringResource(R.string.tab_projects)) { padding ->
        LazyColumn(
            contentPadding = PaddingValues(top = padding.calculateTopPadding(), bottom = 32.dp),
            verticalArrangement = Arrangement.spacedBy(12.dp),
        ) {
            item {
                LazyRow(
                    contentPadding = PaddingValues(horizontal = Dimens.screenPadding),
                    horizontalArrangement = Arrangement.spacedBy(8.dp),
                ) {
                    item { Chip(stringResource(R.string.common_all), filter == null, { filter = null }) }
                    items(ProjectStatus.entries) { status ->
                        Chip(stringResource(status.title), filter == status, { filter = status })
                    }
                }
            }
            if (vm.currentRole == Role.ADMIN) {
                item {
                    AppCard(Modifier.padding(horizontal = Dimens.screenPadding)) {
                        Row(verticalAlignment = Alignment.CenterVertically) {
                            Column(Modifier.weight(1f)) {
                                Text(stringResource(R.string.projects_value), style = MaterialTheme.typography.labelMedium, color = MaterialTheme.colorScheme.onSurfaceVariant)
                                Text(Format.money(vm.projects.sumOf { it.value }), style = MaterialTheme.typography.titleLarge)
                            }
                            Column(horizontalAlignment = Alignment.End) {
                                Text(stringResource(R.string.home_active_projects), style = MaterialTheme.typography.labelMedium, color = MaterialTheme.colorScheme.onSurfaceVariant)
                                Text("${vm.projects.count { it.status != ProjectStatus.COMPLETED }}", style = MaterialTheme.typography.titleLarge)
                            }
                        }
                    }
                }
            }
            if (items.isEmpty()) {
                item {
                    Box(Modifier.fillMaxWidth().padding(top = 80.dp), contentAlignment = Alignment.Center) {
                        Text(stringResource(R.string.projects_empty), color = MaterialTheme.colorScheme.onSurfaceVariant)
                    }
                }
            }
            items(items, key = { it.id }) { project ->
                Box(Modifier.padding(horizontal = Dimens.screenPadding)) {
                    ProjectSummaryCard(project, vm.currentRole) { nav.navigate(Routes.project(project.id)) }
                }
            }
        }
    }
}
