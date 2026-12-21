import SwiftUI
import UIKit

struct BrandMark: View {
    var size: CGFloat = 56

    var body: some View {
        Image(systemName: "sparkle")
            .font(.system(size: size * 0.46, weight: .semibold))
            .foregroundStyle(Palette.inkContrast)
            .frame(width: size, height: size)
            .background(Circle().fill(Palette.ink))
            .accessibilityHidden(true)
    }
}

struct SectionHeader: View {
    let titleKey: String
    var actionKey: String? = nil
    var action: (() -> Void)? = nil

    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            Text(key: titleKey)
                .font(.title3.weight(.bold))
            Spacer()
            if let actionKey, let action {
                Button(action: action) {
                    Text(key: actionKey)
                }
                .buttonStyle(.secondaryCapsuleCompact)
            }
        }
    }
}

/// Selectable capsule used for filters and options.
struct Chip: View {
    let titleKey: String
    var symbol: String? = nil
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 6) {
                if let symbol { Image(systemName: symbol) }
                Text(key: titleKey)
            }
            .font(.subheadline.weight(.semibold))
            .padding(.horizontal, 16)
            .frame(height: 36)
            .foregroundStyle(isSelected ? Palette.inkContrast : Palette.ink)
            .background(Capsule().fill(isSelected ? Palette.ink : Palette.surface))
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .animation(.snappy(duration: 0.2), value: isSelected)
        .sensoryFeedback(.selection, trigger: isSelected)
    }
}

/// Same as `Chip` but for a raw (non-localized) label such as a price range.
struct RawChip: View {
    let title: String
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(verbatim: title)
                .font(.subheadline.weight(.semibold))
                .padding(.horizontal, 16)
                .frame(height: 36)
                .foregroundStyle(isSelected ? Palette.inkContrast : Palette.ink)
                .background(Capsule().fill(isSelected ? Palette.ink : Palette.surface))
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .animation(.snappy(duration: 0.2), value: isSelected)
    }
}

struct StatusBadge: View {
    let titleKey: String
    var color: Color = .secondary

    var body: some View {
        Text(key: titleKey)
            .font(.caption.weight(.semibold))
            .padding(.horizontal, 10)
            .padding(.vertical, 4)
            .foregroundStyle(color)
            .background(Capsule().fill(color.opacity(0.14)))
    }
}

extension RequestStatus {
    var color: Color {
        switch self {
        case .new: .blue
        case .quoting: .orange
        case .approved: .green
        case .rejected: .red
        }
    }
}

extension ProjectStatus {
    var color: Color {
        switch self {
        case .inProgress: .blue
        case .review: .orange
        case .completed: .green
        }
    }
}

extension LeadTemperature {
    var color: Color {
        switch self {
        case .hot: .red
        case .warm: .orange
        case .new: .blue
        case .converted: .green
        case .lost: .secondary
        }
    }
}

struct Avatar: View {
    let name: String
    var image: UIImage? = nil
    var size: CGFloat = 44

    var body: some View {
        Group {
            if let image {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
            } else {
                Text(verbatim: Format.initials(name))
                    .font(.system(size: size * 0.36, weight: .semibold))
                    .foregroundStyle(Palette.ink)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(Palette.surfaceRaised)
            }
        }
        .frame(width: size, height: size)
        .clipShape(Circle())
        .overlay(Circle().strokeBorder(.quaternary, lineWidth: 0.5))
    }
}

struct StatTile: View {
    let titleKey: String
    let value: String
    let symbol: String

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Image(systemName: symbol)
                .font(.callout.weight(.semibold))
                .frame(width: 34, height: 34)
                .background(Circle().fill(Palette.background))
            VStack(alignment: .leading, spacing: 2) {
                Text(verbatim: value)
                    .font(.title2.weight(.bold))
                    .monospacedDigit()
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                Text(key: titleKey)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
        }
        .card()
    }
}

/// Round icon with a caption underneath.
struct QuickAction: View {
    let titleKey: String
    let symbol: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 8) {
                Image(systemName: symbol)
                    .font(.title3.weight(.medium))
                    .foregroundStyle(Palette.ink)
                    .frame(width: 58, height: 58)
                    .background(Circle().fill(Palette.surface))
                Text(key: titleKey)
                    .font(.caption.weight(.medium))
                    .foregroundStyle(Palette.ink)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            .frame(maxWidth: .infinity)
        }
        .buttonStyle(.plain)
    }
}

struct ProgressBar: View {
    let value: Double

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule().fill(Palette.background)
                Capsule().fill(Palette.ink)
                    .frame(width: max(6, geo.size.width * min(max(value, 0), 1)))
            }
        }
        .frame(height: 6)
        .accessibilityElement()
        .accessibilityValue(Text(verbatim: value.formatted(.percent.precision(.fractionLength(0)))))
    }
}

struct ProductArtwork: View {
    let symbol: String
    var height: CGFloat = 120
    var cornerRadius: CGFloat = 18

    var body: some View {
        RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
            .fill(Palette.background)
            .frame(height: height)
            .overlay {
                Image(systemName: symbol)
                    .font(.system(size: height * 0.32, weight: .light))
                    .foregroundStyle(Palette.ink)
            }
    }
}

struct ComingSoonView: View {
    let titleKey: String
    var symbol = "sparkles"

    var body: some View {
        ContentUnavailableView {
            Label(LocalizedStringKey("common.coming_soon"), systemImage: symbol)
        } description: {
            Text("common.coming_soon_desc")
        }
        .navigationTitle(Text(key: titleKey))
        .navigationBarTitleDisplayMode(.inline)
        .pageBackground()
    }
}

/// Native segmented filter bar (UISegmentedControl; a capsule on iOS 26).
struct SegmentedBar<Value: Hashable>: View {
    @Binding var selection: Value
    let options: [Value]
    let title: (Value) -> String

    var body: some View {
        Picker(selection: $selection) {
            ForEach(options, id: \.self) { option in
                Text(verbatim: title(option)).tag(option)
            }
        } label: {
            EmptyView()
        }
        .pickerStyle(.segmented)
        .labelsHidden()
        .sensoryFeedback(.selection, trigger: selection)
    }
}

extension SegmentedBar {
    /// "All" followed by every case, for optional filters.
    init<Item: Hashable>(
        selection: Binding<Item?>,
        all items: [Item],
        title: @escaping (Item) -> String
    ) where Value == Item? {
        self.init(selection: selection, options: [nil] + items.map(Optional.some)) { item in
            item.map(title) ?? L("common.all")
        }
    }
}
