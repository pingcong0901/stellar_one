import SwiftUI

// MARK: - Category grid (Custom page)

/// Two-column grid of price-list categories; each opens its feature list.
struct FeatureGroupGrid: View {
    @Environment(AppState.self) private var app
    private let columns = [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)]

    var body: some View {
        LazyVGrid(columns: columns, spacing: 12) {
            ForEach(app.featureGroups) { group in
                let inGroup = app.features.filter { $0.groupCode == group.code }
                let picked = inGroup.filter { app.featureSelection[$0.code] != nil }.count
                NavigationLink {
                    FeatureGroupView(group: group)
                } label: {
                    GroupTile(group: group, count: inGroup.count, picked: picked)
                }
                .buttonStyle(.plain)
            }
        }
    }
}

private struct GroupTile: View {
    let group: FeatureGroup
    let count: Int
    let picked: Int

    private var active: Bool { picked > 0 }

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: group.symbol)
                .font(.callout)
                .frame(width: 36, height: 36)
                .background(Circle().fill(active ? Palette.inkContrast.opacity(0.15) : Palette.background))
            VStack(alignment: .leading, spacing: 2) {
                Text(verbatim: group.name.current)
                    .font(.footnote.weight(.semibold))
                    .lineLimit(3)
                    .multilineTextAlignment(.leading)
                Text(verbatim: active ? L("custom.group_selected", picked) : L("custom.group_count", count))
                    .font(.caption2)
                    .opacity(0.7)
            }
            Spacer(minLength: 0)
        }
        .foregroundStyle(active ? Palette.inkContrast : Palette.ink)
        .padding(12)
        .frame(maxWidth: .infinity, minHeight: 76, maxHeight: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: Metrics.cardRadius, style: .continuous)
                .fill(active ? Palette.ink : Palette.surface)
        )
        .contentShape(RoundedRectangle(cornerRadius: Metrics.cardRadius, style: .continuous))
        .animation(.snappy(duration: 0.2), value: active)
    }
}

// MARK: - Selection summary (Custom page)

/// The customer's pick with quantities and reference totals.
struct SelectedFeaturesCard: View {
    @Environment(AppState.self) private var app

    var body: some View {
        let picked = app.selectedFeatures
        if !picked.isEmpty {
            VStack(alignment: .leading, spacing: 14) {
                Text(verbatim: L("custom.selected_count", picked.count))
                    .font(.subheadline.weight(.semibold))
                ForEach(picked) { feature in
                    HStack(spacing: 8) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(verbatim: feature.name.current)
                                .font(.subheadline)
                                .lineLimit(2)
                            Text(verbatim: feature.priceLabel)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        Spacer(minLength: 8)
                        if feature.unit.countable {
                            FeatureQuantityStepper(value: app.featureSelection[feature.code] ?? 1) {
                                app.setFeatureQuantity(feature.code, $0)
                            }
                        }
                        Button {
                            withAnimation(.snappy) { app.toggleFeature(feature.code) }
                        } label: {
                            Image(systemName: "xmark")
                        }
                        .buttonStyle(.circleIcon(size: 32))
                        .accessibilityLabel(Text("custom.remove"))
                    }
                }
                EstimateBox(estimate: app.featureEstimate)
                Text("custom.est_note")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
            .card()
        }
    }
}

private struct EstimateBox: View {
    let estimate: FeatureEstimate

    var body: some View {
        VStack(spacing: 6) {
            line("custom.est_once", estimate.onceSen)
            line("custom.est_monthly", estimate.monthlySen)
            line("custom.est_yearly", estimate.yearlySen)
        }
        .padding(14)
        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Palette.background))
    }

    @ViewBuilder
    private func line(_ key: String, _ sen: Int) -> some View {
        if sen > 0 {
            HStack {
                Text(key: key).font(.subheadline)
                Spacer()
                Text(verbatim: L("price.from", Format.sen(sen)))
                    .font(.subheadline.weight(.semibold))
                    .contentTransition(.numericText())
            }
        }
    }
}

/// Capsule − n + control for features priced per page / screen / video / hour.
struct FeatureQuantityStepper: View {
    let value: Int
    let onChange: (Int) -> Void

    var body: some View {
        HStack(spacing: 2) {
            step("minus", enabled: value > 1) { onChange(value - 1) }
            Text(verbatim: "\(value)")
                .font(.footnote.weight(.semibold).monospacedDigit())
                .frame(minWidth: 24)
                .contentTransition(.numericText())
            step("plus", enabled: value < 999) { onChange(value + 1) }
        }
        .padding(2)
        .background(Capsule().fill(Palette.control))
        .accessibilityElement(children: .combine)
        .accessibilityLabel(Text("custom.quantity"))
        .accessibilityValue(Text(verbatim: "\(value)"))
        .accessibilityAdjustableAction { direction in
            switch direction {
            case .increment: if value < 999 { onChange(value + 1) }
            case .decrement: if value > 1 { onChange(value - 1) }
            @unknown default: break
            }
        }
    }

    private func step(_ symbol: String, enabled: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.caption.weight(.bold))
                .frame(width: 28, height: 28)
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .disabled(!enabled)
        .opacity(enabled ? 1 : 0.3)
        .sensoryFeedback(.selection, trigger: value)
    }
}

// MARK: - Feature list (one category)

/// Tap a card for the full description; tap the circle to add or remove.
struct FeatureGroupView: View {
    @Environment(AppState.self) private var app
    @Environment(\.dismiss) private var dismiss
    let group: FeatureGroup
    @State private var detail: CustomFeature?

    private var list: [CustomFeature] { app.features.filter { $0.groupCode == group.code } }

    var body: some View {
        ScrollView {
            LazyVStack(spacing: 12) {
                ForEach(list) { feature in
                    FeatureRow(feature: feature, selected: app.featureSelection[feature.code] != nil) {
                        detail = feature
                    } onToggle: {
                        withAnimation(.snappy) { app.toggleFeature(feature.code) }
                    }
                }
            }
            .padding(.horizontal, Metrics.screenPadding)
            .padding(.vertical, 12)
        }
        .pageBackground()
        .navigationTitle(Text(verbatim: group.name.current))
        .navigationBarTitleDisplayMode(.inline)
        .safeAreaInset(edge: .bottom) {
            if !app.featureSelection.isEmpty {
                Button { dismiss() } label: {
                    Text(verbatim: L("custom.done_selected", app.featureSelection.count))
                }
                .buttonStyle(.primaryCapsule)
                .padding(.horizontal, Metrics.screenPadding)
                .padding(.vertical, 12)
                .background(.bar)
            }
        }
        .navigationDestination(item: $detail) { feature in
            FeatureDetailView(feature: feature)
        }
    }
}

private struct FeatureRow: View {
    let feature: CustomFeature
    let selected: Bool
    let onOpen: () -> Void
    let onToggle: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            Button(action: onOpen) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(verbatim: feature.name.current)
                        .font(.subheadline.weight(.semibold))
                    Text(verbatim: feature.priceLabel)
                        .font(.footnote.weight(.semibold))
                    Text(verbatim: feature.description.current)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .multilineTextAlignment(.leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            Button(action: onToggle) {
                Image(systemName: selected ? "checkmark" : "plus")
                    .contentTransition(.symbolEffect(.replace))
            }
            .buttonStyle(.circleIcon(size: 40, filled: selected))
            .accessibilityLabel(Text(key: selected ? "custom.remove" : "custom.add"))
            .sensoryFeedback(.selection, trigger: selected)
        }
        .padding(.leading, 18)
        .padding(.trailing, 12)
        .padding(.vertical, 16)
        .background(
            RoundedRectangle(cornerRadius: Metrics.cardRadius, style: .continuous)
                .fill(Palette.surface)
        )
    }
}

/// Full page with the feature's description, price and quantity (detail views are pages, not sheets).
private struct FeatureDetailView: View {
    @Environment(AppState.self) private var app
    @Environment(\.dismiss) private var dismiss
    let feature: CustomFeature

    private var selected: Bool { app.featureSelection[feature.code] != nil }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text(verbatim: feature.priceLabel)
                    .font(.title3.weight(.semibold))
                Text(verbatim: feature.description.current)
                    .font(.body)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                if selected && feature.unit.countable {
                    HStack {
                        Text("custom.quantity")
                        Spacer()
                        FeatureQuantityStepper(value: app.featureSelection[feature.code] ?? 1) {
                            app.setFeatureQuantity(feature.code, $0)
                        }
                    }
                    .padding(16)
                    .background(
                        RoundedRectangle(cornerRadius: Metrics.cardRadius, style: .continuous)
                            .fill(Palette.surface)
                    )
                }
                Text("custom.est_note")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(Metrics.screenPadding)
        }
        .pageBackground()
        .navigationTitle(Text(verbatim: feature.name.current))
        .navigationBarTitleDisplayMode(.inline)
        .safeAreaInset(edge: .bottom) {
            Group {
                if selected {
                    Button {
                        app.toggleFeature(feature.code)
                        dismiss()
                    } label: {
                        Text("custom.remove")
                    }
                    .buttonStyle(.secondaryCapsule)
                } else {
                    Button {
                        app.toggleFeature(feature.code)
                        dismiss()
                    } label: {
                        Label { Text("custom.add") } icon: { Image(systemName: "plus") }
                    }
                    .buttonStyle(.primaryCapsule)
                }
            }
            .padding(.horizontal, Metrics.screenPadding)
            .padding(.vertical, 12)
            .background(.bar)
        }
    }
}
