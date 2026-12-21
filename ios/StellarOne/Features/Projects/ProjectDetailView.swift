import SwiftUI

struct ProjectDetailView: View {
    @Environment(AppState.self) private var app
    let project: Project

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Metrics.sectionSpacing) {
                header
                infoCard
                buildCard
                milestones
            }
            .padding(.horizontal, Metrics.screenPadding)
            .padding(.bottom, 24)
        }
        .pageBackground()
        .navigationTitle(Text(verbatim: project.name))
        .navigationBarTitleDisplayMode(.inline)
        .safeAreaInset(edge: .bottom) {
            if app.currentRole != .admin && project.status != .completed {
                Link(destination: AppConfig.supportMailURL) {
                    Label(LocalizedStringKey("projects.contact_pm"), systemImage: "message")
                }
                .buttonStyle(.primaryCapsule)
                .padding(.horizontal, Metrics.screenPadding)
                .padding(.vertical, 12)
                .background(.bar)
            }
        }
    }

    private var header: some View {
        HStack(spacing: 20) {
            ProgressRing(value: project.progress)
                .frame(width: 96, height: 96)
            VStack(alignment: .leading, spacing: 8) {
                StatusBadge(titleKey: project.status.titleKey, color: project.status.color)
                Label {
                    Text(verbatim: L("projects.start", project.start.map(Format.date) ?? "—"))
                } icon: {
                    Image(systemName: "play.circle")
                }
                .font(.subheadline)
                .foregroundStyle(.secondary)
                Label {
                    Text(verbatim: L("projects.due", project.due.map(Format.date) ?? "—"))
                } icon: {
                    Image(systemName: "flag.checkered")
                }
                .font(.subheadline)
                .foregroundStyle(.secondary)
            }
        }
        .padding(.top, 8)
    }

    private var infoCard: some View {
        VStack(spacing: 0) {
            if let client = project.client {
                InfoRow(titleKey: "projects.client", value: client)
                Divider()
            }
            InfoRow(titleKey: "projects.manager", value: project.manager ?? project.developer)
            if app.currentRole != .customer, let agent = project.agent {
                Divider()
                InfoRow(titleKey: "role.agent", value: agent)
            }
            Divider()
            InfoRow(titleKey: "projects.value", value: Format.money(project.value))
            if app.currentRole == .agent {
                Divider()
                InfoRow(titleKey: "projects.commission", value: project.commission.map(Format.money) ?? "—")
            }
        }
        .card(padding: 4)
    }

    /// Build info shown above the milestones.
    private var buildCard: some View {
        HStack(spacing: 0) {
            BuildStat(titleKey: "projects.developer", value: project.developer, symbol: "hammer")
            Divider().frame(height: 44)
            BuildStat(titleKey: "projects.version", value: project.version, symbol: "number")
            Divider().frame(height: 44)
            BuildStat(titleKey: "projects.size", value: project.size, symbol: "internaldrive")
        }
        .card(padding: 14)
    }

    private var milestones: some View {
        VStack(alignment: .leading, spacing: 14) {
            SectionHeader(titleKey: "projects.milestones")
            VStack(alignment: .leading, spacing: 0) {
                ForEach(ProjectStage.allCases) { stage in
                    let done = stage.rawValue < project.stage.rawValue || project.status == .completed
                    let current = stage == project.stage && project.status != .completed
                    HStack(alignment: .top, spacing: 14) {
                        VStack(spacing: 0) {
                            Image(systemName: done ? "checkmark" : (current ? "circle.fill" : "circle"))
                                .font(.system(size: current ? 8 : 12, weight: .bold))
                                .foregroundStyle(done || current ? Palette.inkContrast : Color.secondary)
                                .frame(width: 28, height: 28)
                                .background(Circle().fill(done || current ? Palette.ink : Palette.background))
                                .overlay(Circle().strokeBorder(.quaternary, lineWidth: done || current ? 0 : 1))
                            if stage != ProjectStage.allCases.last {
                                Rectangle()
                                    .fill(done ? Palette.ink : Color.secondary.opacity(0.25))
                                    .frame(width: 2, height: 28)
                            }
                        }
                        Text(key: stage.titleKey)
                            .font(.body.weight(current ? .semibold : .regular))
                            .foregroundStyle(done || current ? Palette.ink : Color.secondary)
                            .padding(.top, 4)
                        Spacer()
                    }
                }
            }
            .card()
        }
    }
}

private struct InfoRow: View {
    let titleKey: String
    let value: String

    var body: some View {
        HStack {
            Text(key: titleKey).foregroundStyle(.secondary)
            Spacer()
            Text(verbatim: value).fontWeight(.medium)
        }
        .font(.subheadline)
        .padding(.horizontal, 14)
        .padding(.vertical, 14)
    }
}

struct ProgressRing: View {
    let value: Double

    var body: some View {
        ZStack {
            Circle().stroke(Palette.surface, lineWidth: 10)
            Circle()
                .trim(from: 0, to: value)
                .stroke(Palette.ink, style: StrokeStyle(lineWidth: 10, lineCap: .round))
                .rotationEffect(.degrees(-90))
            Text(verbatim: value.formatted(.percent.precision(.fractionLength(0))))
                .font(.headline.monospacedDigit())
        }
    }
}

private struct BuildStat: View {
    let titleKey: String
    let value: String
    let symbol: String

    var body: some View {
        VStack(spacing: 6) {
            Image(systemName: symbol)
                .font(.footnote.weight(.semibold))
                .foregroundStyle(.secondary)
            Text(verbatim: value)
                .font(.subheadline.weight(.semibold))
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            Text(key: titleKey)
                .font(.caption2)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
    }
}
