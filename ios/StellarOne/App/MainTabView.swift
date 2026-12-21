import SwiftUI

/// The five pages shared by every role. Each page renders role-specific content.
struct MainTabView: View {
    @Environment(AppState.self) private var app

    var body: some View {
        @Bindable var app = app
        TabView(selection: $app.selectedTab) {
            HomeView()
                .tabItem { Label("tab.home", systemImage: "house") }
                .tag(AppTab.home)
            ShopView()
                .tabItem { Label("tab.shop", systemImage: "bag") }
                .tag(AppTab.shop)
                .badge(app.currentRole == .customer ? app.cartCount : 0)
            CustomView()
                .tabItem { Label("tab.custom", systemImage: "wand.and.stars") }
                .tag(AppTab.custom)
            ProjectsView()
                .tabItem { Label("tab.projects", systemImage: "square.stack.3d.up") }
                .tag(AppTab.projects)
            MeView()
                .tabItem { Label("tab.me", systemImage: "person.crop.circle") }
                .tag(AppTab.me)
        }
        .overlay(alignment: .bottom) {
            if app.loadFailed {
                // Data could not be loaded (offline / server error): offer a retry.
                Button { app.refresh() } label: {
                    Text(verbatim: L("common.network") + "  ·  " + L("common.retry"))
                        .font(.subheadline.weight(.semibold))
                        .padding(.horizontal, 20)
                        .padding(.vertical, 12)
                        .background(Capsule().fill(Color.primary))
                        .foregroundStyle(Color(uiColor: .systemBackground))
                }
                .padding(.bottom, 64)
            }
        }
    }
}
