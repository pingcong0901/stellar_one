import SwiftUI
import UIKit

struct MeView: View {
    @Environment(AppState.self) private var app
    @Environment(\.openURL) private var openURL
    @AppStorage(AppearanceMode.storageKey) private var appearance = AppearanceMode.system.rawValue

    var body: some View {
        @Bindable var app = app
        NavigationStack {
            List {
                Section {
                    NavigationLink {
                        ProfileView()
                    } label: {
                        profileCard
                    }
                }
                .listRowBackground(Palette.surface)

                Section {
                    ForEach(workspaceItems) { item in
                        NavigationLink {
                            ComingSoonView(titleKey: item.titleKey, symbol: item.symbol)
                        } label: {
                            MenuRow(titleKey: item.titleKey, symbol: item.symbol)
                        }
                    }
                    if app.currentRole == .agent {
                        referralRow
                    }
                } header: {
                    Text(key: app.currentRole == .customer ? "me.account" : "me.workspace")
                }
                .listRowBackground(Palette.surface)

                Section {
                    Button {
                        if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
                    } label: {
                        HStack {
                            MenuRow(titleKey: "me.language", symbol: "globe")
                            Spacer()
                            Text(verbatim: currentLanguageName).foregroundStyle(.secondary)
                            Image(systemName: "arrow.up.forward")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(.tertiary)
                        }
                    }
                    .tint(Palette.ink)
                    Picker(selection: $appearance) {
                        ForEach(AppearanceMode.allCases) { mode in
                            Label(LocalizedStringKey(mode.titleKey), systemImage: mode.symbol).tag(mode.rawValue)
                        }
                    } label: {
                        MenuRow(titleKey: "me.appearance", symbol: "circle.lefthalf.filled")
                    }
                    .pickerStyle(.menu)
                    .tint(.secondary)
                    Toggle(isOn: $app.notificationsEnabled) {
                        MenuRow(titleKey: "me.notifications", symbol: "bell")
                    }
                    .tint(.green)
                    NavigationLink {
                        ComingSoonView(titleKey: "me.help", symbol: "questionmark.bubble")
                    } label: {
                        MenuRow(titleKey: "me.help", symbol: "questionmark.bubble")
                    }
                } header: {
                    Text("me.settings")
                }
                .listRowBackground(Palette.surface)

                Section {
                    Picker(selection: Binding(
                        get: { app.currentRole },
                        set: { app.signIn(as: $0) }
                    )) {
                        ForEach(Role.allCases) { role in
                            Label(LocalizedStringKey(role.titleKey), systemImage: role.symbol).tag(role)
                        }
                    } label: {
                        MenuRow(titleKey: "me.switch_role", symbol: "arrow.triangle.2.circlepath")
                    }
                    .pickerStyle(.menu)
                    .tint(.secondary)
                } footer: {
                    VStack(spacing: 4) {
                        Text("me.about")
                        Text(verbatim: L("me.version", AppConfig.version))
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.top, 8)
                }
                .listRowBackground(Palette.surface)

                Section {
                    Button(role: .destructive) {
                        app.signOut()
                    } label: {
                        Text("me.logout")
                            .font(.body.weight(.semibold))
                            .frame(maxWidth: .infinity)
                            .frame(height: 52)
                            .background(Capsule().fill(Color.red.opacity(0.12)))
                    }
                    .buttonStyle(.plain)
                    .foregroundStyle(.red)
                }
                .listRowBackground(Color.clear)
                .listRowInsets(EdgeInsets())
            }
            .monochromeList()
            .navigationTitle(Text("tab.me"))
            .navigationBarTitleDisplayMode(.inline)
        }
    }

    // MARK: Pieces

    private var profileCard: some View {
        HStack(spacing: 14) {
            Avatar(name: app.profile.name, image: app.avatar, size: 64)
            VStack(alignment: .leading, spacing: 4) {
                Text(verbatim: app.profile.name)
                    .font(.title3.weight(.bold))
                    .foregroundStyle(Palette.ink)
                Text(verbatim: app.profile.email)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                HStack(spacing: 6) {
                    Label(LocalizedStringKey(app.currentRole.titleKey), systemImage: app.currentRole.symbol)
                        .foregroundStyle(Palette.inkContrast)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 4)
                        .background(Capsule().fill(Palette.ink))
                    Label(LocalizedStringKey(app.currentRole.membership.titleKey), systemImage: "crown")
                        .foregroundStyle(Color(hex: 0x1A1300))
                        .padding(.horizontal, 10)
                        .padding(.vertical, 4)
                        .background(Capsule().fill(Color(hex: 0xF2C14E)))
                }
                .font(.caption.weight(.semibold))
                .padding(.top, 2)
            }
        }
        .padding(.vertical, 8)
    }

    private var referralRow: some View {
        let code = "STELLAR-DL88"
        return HStack {
            MenuRow(titleKey: "me.referral", symbol: "ticket")
            Spacer()
            Text(verbatim: code)
                .font(.subheadline.monospaced())
                .foregroundStyle(.secondary)
            ShareLink(item: URL(string: AppConfig.referralBase + code)!) {
                Image(systemName: "square.and.arrow.up")
            }
            .buttonStyle(.circleIcon(size: 32))
        }
    }

    private var workspaceItems: [MenuItem] {
        switch app.currentRole {
        case .customer:
            [MenuItem("me.orders", "bag"), MenuItem("me.favorites", "heart"), MenuItem("me.addresses", "mappin.and.ellipse"), MenuItem("me.invoices", "doc.text")]
        case .agent:
            [MenuItem("me.clients", "person.2"), MenuItem("me.wallet", "wallet.pass"), MenuItem("me.performance", "chart.line.uptrend.xyaxis")]
        case .admin:
            [MenuItem("me.users", "person.3"), MenuItem("me.agents", "person.badge.shield.checkmark"), MenuItem("me.products", "shippingbox"), MenuItem("me.reports", "chart.pie")]
        }
    }

    private var currentLanguageName: String {
        let code = Bundle.main.preferredLocalizations.first ?? "en"
        let locale = Locale(identifier: code)
        return locale.localizedString(forIdentifier: code)?.localizedCapitalized ?? code
    }
}

private struct MenuRow: View {
    let titleKey: String
    let symbol: String

    var body: some View {
        Label {
            Text(key: titleKey).foregroundStyle(Palette.ink)
        } icon: {
            Image(systemName: symbol)
                .font(.footnote.weight(.semibold))
                .foregroundStyle(Palette.inkContrast)
                .frame(width: 30, height: 30)
                .background(Circle().fill(Palette.ink))
        }
    }
}

private struct MenuItem: Identifiable {
    let titleKey: String
    let symbol: String
    var id: String { titleKey }

    init(_ titleKey: String, _ symbol: String) {
        self.titleKey = titleKey
        self.symbol = symbol
    }
}
