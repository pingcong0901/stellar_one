import SwiftUI

/// Looks up a key in Localizable.xcstrings. The app uses the native
/// per-app language from iOS Settings, so Bundle.main already resolves
/// to the user's choice (中文 / English / Bahasa Melayu).
func L(_ key: String) -> String {
    String(localized: String.LocalizationValue(key))
}

/// Localized format string, e.g. L("custom.done_selected", count).
func L(_ key: String, _ args: CVarArg...) -> String {
    String(format: L(key), locale: .current, arguments: args)
}

extension Text {
    /// Text from a dynamic catalog key (model enums store keys as String).
    init(key: String) {
        self.init(LocalizedStringKey(key))
    }
}

enum Format {
    static func money(_ amount: Double) -> String {
        "RM " + amount.formatted(.number.precision(.fractionLength(0)))
    }

    /// Integer sen → "RM 1,888" (or "RM 1,888.50" when there are cents).
    static func sen(_ amount: Int) -> String {
        let value = Double(amount) / 100
        return "RM " + value.formatted(.number.precision(.fractionLength(amount % 100 == 0 ? 0 : 2)))
    }

    static func compactMoney(_ amount: Double) -> String {
        "RM " + amount.formatted(.number.notation(.compactName).precision(.fractionLength(0...1)))
    }

    static func date(_ date: Date) -> String {
        date.formatted(.dateTime.day().month(.abbreviated).year())
    }

    static func relative(_ date: Date) -> String {
        date.formatted(.relative(presentation: .named))
    }

    static func initials(_ name: String) -> String {
        name.split(separator: " ").prefix(2).compactMap(\.first).map(String.init).joined()
    }
}
