import SwiftUI

struct ProjectsView: View {
    @Environment(AppState.self) private var app
    @State private var filter: ProjectStatus?

    private var items: [Project] {
        app.visibleProjects.filter { filter == nil || $0.status == filter }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            Chip(titleKey: "common.all", isSelected: filter == nil) { filter = nil }
                            ForEach(ProjectStatus.allCases) { status in
                                Chip(titleKey: status.titleKey, isSelected: filter == status) { filter = status }
                            }
                        }
                        .padding(.horizontal, Metrics.screenPadding)
                    }

                    if app.currentRole == .admin {
                        summary.padding(.horizontal, Metrics.screenPadding)
                    }

                    if items.isEmpty {
                        ContentUnavailableView(LocalizedStringKey("projects.empty"), systemImage: "square.stack.3d.up.slash")
                            .padding(.top, 60)
                    } else {
                        LazyVStack(spacing: 12) {
                            ForEach(items) { project in
                                NavigationLink(value: project) {
                                    ProjectProgressCard(project: project)
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        .padding(.horizontal, Metrics.screenPadding)
                    }
                }
                .padding(.bottom, 32)
                .animation(.snappy, value: filter)
            }
            .pageBackground()
            .navigationTitle(Text("tab.projects"))
            .navigationBarTitleDisplayMode(.inline)
            .appDestinations()
        }
    }

    private var summary: some View {
        let total = app.projects.reduce(0) { $0 + $1.value }
        return HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text("projects.value").font(.caption).foregroundStyle(.secondary)
                Text(verbatim: Format.money(total)).font(.title3.weight(.bold).monospacedDigit())
            }
            Spacer()
            VStack(alignment: .trailing, spacing: 2) {
                Text("home.active_projects").font(.caption).foregroundStyle(.secondary)
                Text(verbatim: "\(app.projects.filter { $0.status != .completed }.count)")
                    .font(.title3.weight(.bold).monospacedDigit())
            }
        }
        .card()
    }
}
