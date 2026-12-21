import StripePaymentSheet
import SwiftUI
import UIKit

@main
struct StellarOneApp: App {
    @State private var app = AppState()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(app)
                .onOpenURL { url in
                    // Completes Stripe redirects (bank / wallet authentication).
                    _ = StripeAPI.handleURLCallback(with: url)
                }
        }
    }
}

struct RootView: View {
    @Environment(AppState.self) private var app
    @AppStorage(AppearanceMode.storageKey) private var appearance = AppearanceMode.system.rawValue

    var body: some View {
        ZStack {
            if app.restoring {
                BrandMark(size: 64)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .pageBackground()
            } else if app.role == nil {
                LoginView()
                    .transition(.opacity)
            } else {
                MainTabView()
                    .transition(.opacity)
            }
        }
        .animation(.smooth, value: app.role)
        .animation(.smooth, value: app.restoring)
        .onAppear { applyAppearance() }
        .onChange(of: appearance) { applyAppearance() }
    }

    /// Native override on every window, so sheets and alerts follow too.
    private func applyAppearance() {
        let style: UIUserInterfaceStyle = switch AppearanceMode(rawValue: appearance) ?? .system {
        case .system: .unspecified
        case .light: .light
        case .dark: .dark
        }
        for scene in UIApplication.shared.connectedScenes {
            guard let windowScene = scene as? UIWindowScene else { continue }
            for window in windowScene.windows {
                window.overrideUserInterfaceStyle = style
            }
        }
    }
}
