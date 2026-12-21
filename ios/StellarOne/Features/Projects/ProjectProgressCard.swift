import SwiftUI

/// Project card whose background fill width shows progress. The fill glides
/// forward to the current progress; completed projects get a subtle lift.
struct ProjectProgressCard: View {
    let project: Project
    @State private var shown: Double = 0
    @State private var lifted = false

    private var isDone: Bool { project.status == .completed }
    private var shape: RoundedRectangle { RoundedRectangle(cornerRadius: Metrics.cardRadius, style: .continuous) }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .top, spacing: 8) {
                Text(verbatim: project.name)
                    .font(.headline)
                    .multilineTextAlignment(.leading)
                Spacer(minLength: 8)
                StatusBadge(titleKey: project.status.titleKey, color: project.status.color)
            }

            HStack(spacing: 16) {
                person(titleKey: "projects.manager", name: project.manager ?? project.developer)
                if let agent = project.agent {
                    person(titleKey: "role.agent", name: agent)
                }
            }

            HStack(spacing: 6) {
                Image(systemName: "hammer")
                Text(key: project.stage.titleKey).fontWeight(.semibold)
                Text(verbatim: project.progress.formatted(.percent.precision(.fractionLength(0))))
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
                Spacer()
                Image(systemName: "calendar")
                    .foregroundStyle(.secondary)
                Text(verbatim: L("projects.due", project.due.map(Format.date) ?? "—"))
                    .foregroundStyle(.secondary)
            }
            .font(.caption)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background {
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Palette.surface
                    Rectangle()
                        .fill(Palette.ink.opacity(0.08))
                        .frame(width: geo.size.width * shown)
                }
            }
        }
        .clipShape(shape)
        .overlay(shape.strokeBorder(Palette.ink.opacity(lifted ? 0.12 : 0), lineWidth: 1))
        .brightness(lifted ? 0.04 : 0)
        .scaleEffect(lifted ? 1.005 : 1)
        .contentShape(shape)
        .onAppear(perform: animateIn)
        .onChange(of: project.progress) { animateIn() }
        .accessibilityElement(children: .combine)
    }

    private func person(titleKey: String, name: String) -> some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(key: titleKey)
                .font(.caption2)
                .foregroundStyle(.secondary)
            Text(verbatim: name)
                .font(.subheadline.weight(.medium))
        }
    }

    private func animateIn() {
        withAnimation(.smooth(duration: 1.1)) {
            shown = min(max(project.progress, 0), 1)
        } completion: {
            guard isDone else { return }
            withAnimation(.easeOut(duration: 0.45)) { lifted = true }
        }
    }
}
