import SwiftUI
import Charts

struct HomeView: View {
    @Environment(AppState.self) private var app

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Metrics.sectionSpacing) {
                    switch app.currentRole {
                    case .customer: CustomerHome()
                    case .agent: AgentHome()
                    case .admin: AdminHome()
                    }
                }
                .padding(.horizontal, Metrics.screenPadding)
                .padding(.bottom, 32)
            }
            .pageBackground()
            .navigationTitle(L("home.greeting", app.currentRole == .admin ? L("role.admin") : app.firstName))
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        app.selectedTab = .me
                    } label: {
                        Image(systemName: "bell")
                    }
                    .accessibilityLabel(Text("me.notifications"))
                }
            }
            .appDestinations()
        }
    }
}

/// Shared push destinations for every tab's NavigationStack.
extension View {
    func appDestinations() -> some View {
        navigationDestination(for: Product.self) { ProductDetailView(productID: $0.id) }
            .navigationDestination(for: Project.self) { ProjectDetailView(project: $0) }
    }
}

// MARK: - Customer

private struct CustomerHome: View {
    @Environment(AppState.self) private var app

    var body: some View {
        HeroCard {
            app.selectedTab = .custom
        }

        HStack(spacing: 8) {
            QuickAction(titleKey: "tab.shop", symbol: "bag") { app.selectedTab = .shop }
            QuickAction(titleKey: "tab.custom", symbol: "wand.and.stars") { app.selectedTab = .custom }
            QuickAction(titleKey: "tab.projects", symbol: "square.stack.3d.up") { app.selectedTab = .projects }
            QuickAction(titleKey: "home.support", symbol: "bubble.left.and.text.bubble.right") { app.selectedTab = .me }
        }

        if let project = app.visibleProjects.first(where: { $0.status != .completed }) {
            VStack(alignment: .leading, spacing: 14) {
                SectionHeader(titleKey: "home.my_project")
                NavigationLink(value: project) {
                    ProjectSummaryCard(project: project)
                }
                .buttonStyle(.plain)
            }
        }

        VStack(alignment: .leading, spacing: 14) {
            SectionHeader(titleKey: "home.featured", actionKey: "home.see_all") {
                app.selectedTab = .shop
            }
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 12) {
                    ForEach(app.products.prefix(4)) { product in
                        NavigationLink(value: product) {
                            ProductCard(product: product)
                                .frame(width: 180)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .scrollTargetLayout()
            }
            .scrollTargetBehavior(.viewAligned)
            .scrollClipDisabled()
        }
    }
}

private struct HeroCard: View {
    let action: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            Image(systemName: "sparkle")
                .font(.title2.weight(.semibold))
            VStack(alignment: .leading, spacing: 6) {
                Text("home.hero.title")
                    .font(.title.weight(.bold))
                Text("home.hero.subtitle")
                    .font(.subheadline)
                    .opacity(0.7)
            }
            Button(action: action) {
                HStack(spacing: 6) {
                    Text("home.hero.cta")
                    Image(systemName: "arrow.right")
                }
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Palette.ink)
                .padding(.horizontal, 20)
                .frame(height: 44)
                .background(Capsule().fill(Palette.background))
            }
            .buttonStyle(.plain)
        }
        .foregroundStyle(Palette.inkContrast)
        .padding(24)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 28, style: .continuous)
                .fill(Palette.ink)
        )
    }
}

// MARK: - Agent

private struct AgentHome: View {
    @Environment(AppState.self) private var app

    private let columns = [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)]

    var body: some View {
        LazyVGrid(columns: columns, spacing: 12) {
            StatTile(titleKey: "home.commission_month", value: Format.money(8420), symbol: "banknote")
            StatTile(titleKey: "home.active_clients", value: "12", symbol: "person.2")
            StatTile(titleKey: "home.leads", value: "28", symbol: "scope")
            StatTile(titleKey: "home.conversion", value: 0.32.formatted(.percent), symbol: "chart.line.uptrend.xyaxis")
        }

        HStack(spacing: 8) {
            QuickAction(titleKey: "home.new_lead", symbol: "person.badge.plus") { app.selectedTab = .custom }
            ShareLink(item: AppConfig.catalogURL) {
                QuickActionLabel(titleKey: "home.share_catalog", symbol: "square.and.arrow.up")
            }
            .buttonStyle(.plain)
            QuickAction(titleKey: "home.create_quote", symbol: "doc.badge.plus") { app.selectedTab = .custom }
        }

        VStack(alignment: .leading, spacing: 14) {
            SectionHeader(titleKey: "home.recent_leads")
            VStack(spacing: 0) {
                ForEach(MockData.leads) { lead in
                    HStack(spacing: 12) {
                        Avatar(name: lead.name)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(verbatim: lead.name).font(.body.weight(.semibold))
                            Text(verbatim: lead.company).font(.footnote).foregroundStyle(.secondary)
                        }
                        Spacer()
                        VStack(alignment: .trailing, spacing: 4) {
                            StatusBadge(titleKey: lead.temperature.titleKey, color: lead.temperature.color)
                            Text(verbatim: Format.money(lead.value))
                                .font(.footnote.monospacedDigit())
                                .foregroundStyle(.secondary)
                        }
                    }
                    .padding(.vertical, 10)
                    if lead.id != MockData.leads.last?.id { Divider().padding(.leading, 56) }
                }
            }
            .card(padding: 12)
        }
    }
}

private struct QuickActionLabel: View {
    let titleKey: String
    let symbol: String

    var body: some View {
        VStack(spacing: 8) {
            Image(systemName: symbol)
                .font(.title3.weight(.medium))
                .frame(width: 58, height: 58)
                .background(Circle().fill(Palette.surface))
            Text(key: titleKey)
                .font(.caption.weight(.medium))
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .foregroundStyle(Palette.ink)
        .frame(maxWidth: .infinity)
    }
}

// MARK: - Admin

private struct AdminHome: View {
    @Environment(AppState.self) private var app

    private let columns = [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)]

    var body: some View {
        LazyVGrid(columns: columns, spacing: 12) {
            StatTile(titleKey: "home.revenue", value: Format.compactMoney(186_400), symbol: "chart.bar")
            StatTile(titleKey: "home.orders", value: "342", symbol: "bag")
            StatTile(titleKey: "home.active_projects", value: "\(app.projects.filter { $0.status != .completed }.count)", symbol: "square.stack.3d.up")
            StatTile(titleKey: "home.agents", value: "46", symbol: "person.2")
        }

        VStack(alignment: .leading, spacing: 14) {
            SectionHeader(titleKey: "home.revenue_trend")
            Chart(MockData.revenue) { point in
                BarMark(
                    x: .value("Month", point.month, unit: .month),
                    y: .value("Revenue", point.amount)
                )
                .foregroundStyle(point.id == MockData.revenue.last?.id ? Palette.ink : Color.secondary.opacity(0.35))
                .cornerRadius(8)
            }
            .chartXAxis {
                AxisMarks(values: .stride(by: .month)) { _ in
                    AxisValueLabel(format: .dateTime.month(.abbreviated), centered: true)
                }
            }
            .chartYAxis(.hidden)
            .frame(height: 160)
            .card()
        }

        HStack(spacing: 8) {
            QuickAction(titleKey: "home.add_product", symbol: "plus") { app.selectedTab = .shop }
            QuickAction(titleKey: "home.manage_users", symbol: "person.3") { app.selectedTab = .me }
            QuickAction(titleKey: "home.reports", symbol: "chart.pie") { app.selectedTab = .me }
        }

        if !app.approvals.isEmpty {
            VStack(alignment: .leading, spacing: 14) {
                SectionHeader(titleKey: "home.pending")
                VStack(spacing: 0) {
                    ForEach(app.approvals) { approval in
                        ApprovalRow(approval: approval)
                        if approval.id != app.approvals.last?.id { Divider().padding(.leading, 56) }
                    }
                }
                .card(padding: 12)
            }
        }

        VStack(alignment: .leading, spacing: 14) {
            SectionHeader(titleKey: "home.activity")
            VStack(spacing: 0) {
                ForEach(MockData.activities) { activity in
                    HStack(spacing: 12) {
                        Image(systemName: activity.kind.symbol)
                            .frame(width: 44, height: 44)
                            .background(Circle().fill(Palette.background))
                        VStack(alignment: .leading, spacing: 2) {
                            Text(verbatim: L(activity.kind.titleKey, activity.argument))
                                .font(.subheadline.weight(.medium))
                            Text(verbatim: Format.relative(activity.date))
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                    }
                    .padding(.vertical, 8)
                }
            }
            .card(padding: 12)
        }
    }
}

private struct ApprovalRow: View {
    @Environment(AppState.self) private var app
    let approval: Approval

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: approval.kind.symbol)
                .frame(width: 44, height: 44)
                .background(Circle().fill(Palette.background))
            VStack(alignment: .leading, spacing: 2) {
                Text(key: approval.kind.titleKey).font(.subheadline.weight(.semibold))
                Text(verbatim: approval.subject).font(.caption).foregroundStyle(.secondary)
            }
            Spacer()
            Button {
                withAnimation { app.resolve(approval) }
            } label: {
                Image(systemName: "xmark")
            }
            .buttonStyle(.circleIcon(size: 36))
            .accessibilityLabel(Text("common.reject"))
            Button {
                withAnimation { app.resolve(approval) }
            } label: {
                Image(systemName: "checkmark")
            }
            .buttonStyle(.circleIcon(size: 36, filled: true))
            .accessibilityLabel(Text("common.approve"))
        }
        .padding(.vertical, 8)
    }
}

// MARK: - Shared cards

struct ProjectSummaryCard: View {
    @Environment(AppState.self) private var app
    let project: Project

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(verbatim: project.name)
                        .font(.headline)
                        .multilineTextAlignment(.leading)
                    Text(verbatim: app.currentRole == .customer ? project.manager : project.client)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                StatusBadge(titleKey: project.status.titleKey, color: project.status.color)
            }
            ProgressBar(value: project.progress)
            HStack {
                Text(key: project.stage.titleKey)
                Spacer()
                Text(verbatim: L("projects.due", Format.date(project.due)))
            }
            .font(.caption)
            .foregroundStyle(.secondary)
            if app.currentRole == .agent {
                Divider()
                HStack {
                    Text("projects.commission").foregroundStyle(.secondary)
                    Spacer()
                    Text(verbatim: Format.money(project.commission)).fontWeight(.semibold)
                    StatusBadge(titleKey: project.commissionPaid ? "status.paid" : "status.pending",
                                color: project.commissionPaid ? .green : .orange)
                }
                .font(.subheadline)
            }
        }
        .card()
        .contentShape(Rectangle())
    }
}
