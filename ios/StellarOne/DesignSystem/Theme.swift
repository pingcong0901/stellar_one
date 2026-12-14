import SwiftUI
import UIKit

/// Monochrome palette: pure white in Light, pure black in Dark, following the system.
enum Palette {
    static let background = Color(uiColor: .systemBackground)
    static let surface = Color(uiColor: .secondarySystemBackground)
    static let surfaceRaised = Color(uiColor: .tertiarySystemBackground)
    /// Fill for controls that may sit on top of `surface` (cards).
    static let control = Color(uiColor: .systemGray5)
    static let ink = Color.primary
    /// Text/icon color placed on top of `ink` (white on black, black on white).
    static let inkContrast = Color(uiColor: .systemBackground)
}

enum Metrics {
    static let screenPadding: CGFloat = 20
    static let cardRadius: CGFloat = 22
    static let sectionSpacing: CGFloat = 28
}

// MARK: - Button styles

/// Solid capsule — the main call to action.
struct PrimaryCapsuleButtonStyle: ButtonStyle {
    var fullWidth = true
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.body.weight(.semibold))
            .foregroundStyle(Palette.inkContrast)
            .padding(.horizontal, 24)
            .frame(height: 52)
            .frame(maxWidth: fullWidth ? .infinity : nil)
            .background(Capsule().fill(Palette.ink))
            .opacity(isEnabled ? (configuration.isPressed ? 0.8 : 1) : 0.3)
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .animation(.snappy(duration: 0.2), value: configuration.isPressed)
            .contentShape(Capsule())
    }
}

/// Tinted capsule — secondary actions.
struct SecondaryCapsuleButtonStyle: ButtonStyle {
    var fullWidth = true
    var compact = false
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font((compact ? Font.subheadline : .body).weight(.semibold))
            .foregroundStyle(Palette.ink)
            .padding(.horizontal, compact ? 16 : 24)
            .frame(height: compact ? 36 : 52)
            .frame(maxWidth: fullWidth ? .infinity : nil)
            .background(Capsule().fill(Palette.control))
            .opacity(isEnabled ? (configuration.isPressed ? 0.7 : 1) : 0.3)
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .animation(.snappy(duration: 0.2), value: configuration.isPressed)
            .contentShape(Capsule())
    }
}

/// Round icon button. Uses Liquid Glass on iOS 26+.
struct CircleIconButtonStyle: ButtonStyle {
    var size: CGFloat = 44
    var filled = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: size * 0.4, weight: .semibold))
            .foregroundStyle(filled ? Palette.inkContrast : Palette.ink)
            .frame(width: size, height: size)
            .modifier(CircleBackground(filled: filled))
            .opacity(configuration.isPressed ? 0.7 : 1)
            .scaleEffect(configuration.isPressed ? 0.92 : 1)
            .animation(.snappy(duration: 0.2), value: configuration.isPressed)
            .contentShape(Circle())
    }
}

private struct CircleBackground: ViewModifier {
    let filled: Bool

    @ViewBuilder
    func body(content: Content) -> some View {
        if filled {
            content.background(Circle().fill(Palette.ink))
        } else {
            tonal(content)
        }
    }

    @ViewBuilder
    private func tonal(_ content: Content) -> some View {
        #if compiler(>=6.2)
        if #available(iOS 26.0, *) {
            // Liquid Glass when built with the iOS 26 SDK (Xcode 26+).
            content.glassEffect(.regular.interactive(), in: Circle())
        } else {
            content.background(Circle().fill(Palette.control))
        }
        #else
        content.background(Circle().fill(Palette.control))
        #endif
    }
}

extension ButtonStyle where Self == PrimaryCapsuleButtonStyle {
    static var primaryCapsule: Self { .init() }
    static var primaryCapsuleCompact: Self { .init(fullWidth: false) }
}

extension ButtonStyle where Self == SecondaryCapsuleButtonStyle {
    static var secondaryCapsule: Self { .init() }
    static var secondaryCapsuleCompact: Self { .init(fullWidth: false, compact: true) }
}

extension ButtonStyle where Self == CircleIconButtonStyle {
    static func circleIcon(size: CGFloat, filled: Bool = false) -> Self { .init(size: size, filled: filled) }
}

// MARK: - Surfaces

struct CardModifier: ViewModifier {
    var padding: CGFloat = 16

    func body(content: Content) -> some View {
        content
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: Metrics.cardRadius, style: .continuous)
                    .fill(Palette.surface)
            )
    }
}

extension View {
    func card(padding: CGFloat = 16) -> some View { modifier(CardModifier(padding: padding)) }

    /// Pure white / black page background.
    func pageBackground() -> some View {
        background(Palette.background.ignoresSafeArea())
    }
}

extension View {
    /// Lists/forms on a pure white/black page with soft grouped rows.
    func monochromeList() -> some View {
        scrollContentBackground(.hidden)
            .background(Palette.background.ignoresSafeArea())
    }
}
