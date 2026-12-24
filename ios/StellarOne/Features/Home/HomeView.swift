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
            .overlay(alignment: .bottomTrailing) { supportButton }
            .navigationTitle(L("tab.home"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    NavigationLink {
                        NotificationsView()
                    } label: {
                        Image(systemName: app.unreadCount > 0 ? "bell.badge" : "bell")
                            .symbolRenderingMode(.palette)
                            .foregroundStyle(Color.red, Palette.ink)
                    }
                    .accessibilityLabel(Text("me.notifications"))
                    .accessibilityValue(Text(verbatim: "\(app.unreadCount)"))
                }
            }
            .appDestinations()
        }
    }
}

extension HomeView {
    /// Floating WhatsApp customer-service button, just above the tab bar on the right.
    private var supportButton: some View {
        Link(destination: AppConfig.whatsappURL) {
            Image(systemName: "phone.bubble.fill")
        }
        .buttonStyle(.circleIcon(size: 56, filled: true))
        .shadow(color: .black.opacity(0.18), radius: 12, y: 6)
        .padding(.trailing, Metrics.screenPadding)
        .padding(.bottom, 12)
        .accessibilityLabel(Text("home.whatsapp"))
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
        AdCarousel(ads: app.banners.isEmpty ? AdBanner.defaults : app.banners)

        VStack(alignment: .leading, spacing: 14) {
            SectionHeader(titleKey: "home.my_project")
            if let project = app.visibleProjects.first(where: { $0.status != .completed }) {
                NavigationLink(value: project) {
                    ProjectProgressCard(project: project)
                }
                .buttonStyle(.plain)
            } else {
                Button { app.selectedTab = .shop } label: { NoProjectCard() }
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

/// Placeholder in the progress-card slot before the customer has a project.
private struct NoProjectCard: View {
    var body: some View {
        HStack(spacing: 14) {
            VStack(alignment: .leading, spacing: 6) {
                Text("home.no_project")
                    .font(.headline)
                    .foregroundStyle(Palette.ink)
                Text("home.no_project_hint")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
            Image(systemName: "chevron.right")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.tertiary)
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: Metrics.cardRadius, style: .continuous).fill(Palette.surface))
    }
}

// MARK: - Agent

private struct AgentHome: View {
    @Environment(AppState.self) private var app

    private let columns = [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)]

    var body: some View {
        AdCarousel(ads: app.banners.isEmpty ? AdBanner.defaults : app.banners)

        LazyVGrid(columns: columns, spacing: 12) {
            StatTile(titleKey: "home.commission_month", value: Format.money(app.commissionThisMonth), symbol: "banknote")
            StatTile(titleKey: "home.active_clients", value: "\(app.agentCustomers.count)", symbol: "person.2")
            StatTile(titleKey: "home.leads", value: "\(app.leads.count)", symbol: "scope")
            StatTile(titleKey: "home.conversion", value: app.leadConversion.formatted(.percent.precision(.fractionLength(0))), symbol: "chart.line.uptrend.xyaxis")
        }

        HStack(spacing: 8) {
            QuickAction(titleKey: "home.new_lead", symbol: "person.badge.plus") { app.selectedTab = .custom }
            ShareLink(item: AppConfig.catalogURL) {
                QuickActionLabel(titleKey: "home.share_catalog", symbol: "square.and.arrow.up")
            }
            .buttonStyle(.plain)
            QuickAction(titleKey: "home.create_quote", symbol: "doc.badge.plus") { app.selectedTab = .custom }
        }

        let leads = Array(app.leads.prefix(5))
        if !leads.isEmpty {
        VStack(alignment: .leading, spacing: 14) {
            SectionHeader(titleKey: "home.recent_leads")
            VStack(spacing: 0) {
                ForEach(leads) { lead in
                    HStack(spacing: 12) {
                        Avatar(name: lead.name)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(verbatim: lead.name).font(.body.weight(.semibold))
                            Text(verbatim: lead.company).font(.footnote).foregroundStyle(.secondary)
                        }
                        Spacer()
                        StatusBadge(titleKey: lead.temperature.titleKey, color: lead.temperature.color)
                    }
                    .padding(.vertical, 10)
                    if lead.id != leads.last?.id { Divider().padding(.leading, 56) }
                }
            }
            .card(padding: 12)
        }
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
        AdCarousel(ads: app.banners.isEmpty ? AdBanner.defaults : app.banners)

        LazyVGrid(columns: columns, spacing: 12) {
            StatTile(titleKey: "home.revenue", value: Format.compactMoney(Double(app.paidOrders.reduce(0) { $0 + $1.amountPaidSen }) / 100), symbol: "chart.bar")
            StatTile(titleKey: "home.orders", value: "\(app.paidOrders.count)", symbol: "bag")
            StatTile(titleKey: "home.active_projects", value: "\(app.projects.filter { $0.status != .completed }.count)", symbol: "square.stack.3d.up")
            StatTile(titleKey: "home.agents", value: "\(app.agentCount)", symbol: "person.2")
        }

        VStack(alignment: .leading, spacing: 14) {
            SectionHeader(titleKey: "home.revenue_trend")
            let revenue = app.revenueByMonth()
            Chart(revenue) { point in
                BarMark(
                    x: .value("Month", point.month, unit: .month),
                    y: .value("Revenue", point.amount)
                )
                .foregroundStyle(point.id == revenue.last?.id ? Palette.ink : Color.secondary.opacity(0.35))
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

        let activities = app.activities
        if !activities.isEmpty {
        VStack(alignment: .leading, spacing: 14) {
            SectionHeader(titleKey: "home.activity")
            VStack(spacing: 0) {
                ForEach(activities) { activity in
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
                withAnimation { app.resolve(approval, approve: false) }
            } label: {
                Image(systemName: "xmark")
            }
            .buttonStyle(.circleIcon(size: 36))
            .accessibilityLabel(Text("common.reject"))
            Button {
                withAnimation { app.resolve(approval, approve: true) }
            } label: {
                Image(systemName: "checkmark")
            }
            .buttonStyle(.circleIcon(size: 36, filled: true))
            .accessibilityLabel(Text("common.approve"))
        }
        .padding(.vertical, 8)
    }
}
