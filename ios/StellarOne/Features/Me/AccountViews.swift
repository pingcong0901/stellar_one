import SwiftUI

/// Order history from so_orders (+ so_order_items). RLS: own orders; agents also see assigned customers'.
struct OrdersView: View {
    @Environment(AppState.self) private var app

    var body: some View {
        Group {
            if app.orders.isEmpty {
                ContentUnavailableView(LocalizedStringKey("orders.empty"), systemImage: "bag")
            } else {
                ScrollView {
                    LazyVStack(spacing: 10) {
                        ForEach(app.orders) { order in
                            OrderCard(order: order)
                        }
                    }
                    .padding(.horizontal, Metrics.screenPadding)
                    .padding(.vertical, 8)
                }
            }
        }
        .pageBackground()
        .navigationTitle(Text("me.orders"))
        .navigationBarTitleDisplayMode(.inline)
        .refreshable { await app.refreshNow() }
    }
}

private struct OrderCard: View {
    let order: Order

    private var statusColor: Color {
        switch order.status {
        case .paid: .green
        case .partiallyPaid, .pendingPayment: .orange
        default: .secondary
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(verbatim: order.orderNo).font(.subheadline.weight(.semibold))
                    Text(verbatim: Format.relative(order.createdAt)).font(.caption).foregroundStyle(.secondary)
                }
                Spacer()
                StatusBadge(titleKey: order.status.titleKey, color: statusColor)
            }
            ForEach(order.items, id: \.sku) { item in
                HStack {
                    Text(verbatim: "\(item.names.current) × \(item.quantity)").font(.subheadline)
                    Spacer()
                    Text(verbatim: Format.sen(item.unitPriceSen * item.quantity)).font(.subheadline.monospacedDigit())
                }
            }
            Divider()
            Text(verbatim: L("order.contract", Format.sen(order.contractTotalSen)))
                .font(.caption)
                .foregroundStyle(.secondary)
            if order.amountDueSen != order.contractTotalSen {
                Text(verbatim: L("shop.due_now") + " " + Format.sen(order.amountDueSen))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            if order.amountPaidSen > 0 {
                Text(verbatim: L("order.paid", Format.sen(order.amountPaidSen)))
                    .font(.subheadline.weight(.semibold))
            }
        }
        .card()
    }
}

/// Invoices issued by the webhook after payment (so_invoices).
struct InvoicesView: View {
    @Environment(AppState.self) private var app

    var body: some View {
        let orderNo = Dictionary(app.orders.map { ($0.id, $0.orderNo) }, uniquingKeysWith: { a, _ in a })
        Group {
            if app.invoices.isEmpty {
                ContentUnavailableView(LocalizedStringKey("invoices.empty"), systemImage: "doc.text")
            } else {
                ScrollView {
                    LazyVStack(spacing: 10) {
                        ForEach(app.invoices) { invoice in
                            NavigationLink {
                                InvoiceDetailView(invoice: invoice)
                            } label: {
                                VStack(alignment: .leading, spacing: 8) {
                                    HStack(spacing: 12) {
                                        Image(systemName: "doc.text")
                                            .frame(width: 40, height: 40)
                                            .background(Circle().fill(Palette.background))
                                        VStack(alignment: .leading, spacing: 2) {
                                            Text(verbatim: invoice.invoiceNo).font(.subheadline.weight(.semibold))
                                            Text(verbatim: [orderNo[invoice.orderId], Format.date(invoice.issuedAt)].compactMap { $0 }.joined(separator: " · "))
                                                .font(.caption)
                                                .foregroundStyle(.secondary)
                                        }
                                        Spacer()
                                        Text(verbatim: Format.sen(invoice.totalPaidSen)).font(.subheadline.weight(.semibold).monospacedDigit())
                                    }
                                    Text(verbatim: "\(invoice.issuerName) · SSM \(invoice.issuerRegNo)")
                                        .font(.caption2)
                                        .foregroundStyle(.secondary)
                                }
                                .card()
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.horizontal, Metrics.screenPadding)
                    .padding(.vertical, 8)
                }
            }
        }
        .pageBackground()
        .navigationTitle(Text("me.invoices"))
        .navigationBarTitleDisplayMode(.inline)
    }
}

struct FavoritesView: View {
    @Environment(AppState.self) private var app
    private let columns = [GridItem(.adaptive(minimum: 160), spacing: 12)]

    var body: some View {
        let items = app.products.filter { app.favorites.contains($0.id) }
        Group {
            if items.isEmpty {
                ContentUnavailableView(LocalizedStringKey("shop.empty"), systemImage: "heart")
            } else {
                ScrollView {
                    LazyVGrid(columns: columns, spacing: 12) {
                        ForEach(items) { product in
                            NavigationLink(value: product) { ProductCard(product: product) }
                                .buttonStyle(.plain)
                        }
                    }
                    .padding(.horizontal, Metrics.screenPadding)
                    .padding(.vertical, 8)
                }
            }
        }
        .pageBackground()
        .navigationTitle(Text("me.favorites"))
        .navigationBarTitleDisplayMode(.inline)
        .appDestinations()
    }
}

/// Agent commission wallet: so_agent_commission_balances + so_commissions.
/// Commission unlocks after the 14-day cooling-off period; payouts from RM100 after finance approval.
struct WalletView: View {
    @Environment(AppState.self) private var app
    private let columns = [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)]

    var body: some View {
        let balance = app.commissionBalance
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                LazyVGrid(columns: columns, spacing: 12) {
                    StatTile(titleKey: "wallet.available", value: Format.sen(balance.availableSen), symbol: "wallet.pass")
                    StatTile(titleKey: "wallet.pending", value: Format.sen(balance.pendingSen), symbol: "hourglass")
                    StatTile(titleKey: "wallet.approved", value: Format.sen(balance.approvedSen), symbol: "checkmark.seal")
                    StatTile(titleKey: "wallet.paid", value: Format.sen(balance.paidSen), symbol: "banknote")
                }

                VStack(alignment: .leading, spacing: 6) {
                    Text(verbatim: L("wallet.threshold", Format.sen(balance.thresholdSen))).font(.subheadline.weight(.semibold))
                    Text("wallet.rules").font(.footnote).foregroundStyle(.secondary)
                    if balance.canRequestPayout {
                        Label(LocalizedStringKey("wallet.can_request"), systemImage: "checkmark.circle.fill")
                            .font(.footnote)
                            .foregroundStyle(.green)
                            .padding(.top, 4)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .card()

                if app.commissions.isEmpty {
                    Text("wallet.empty")
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity)
                        .padding(.top, 40)
                }
                ForEach(app.commissions) { commission in
                    CommissionRow(commission: commission, productName: commission.sku.flatMap { sku in app.products.first { $0.id == sku }?.name })
                }
            }
            .padding(.horizontal, Metrics.screenPadding)
            .padding(.vertical, 8)
        }
        .pageBackground()
        .navigationTitle(Text("me.wallet"))
        .navigationBarTitleDisplayMode(.inline)
        .refreshable { await app.refreshNow() }
    }
}

private struct CommissionRow: View {
    let commission: Commission
    let productName: String?

    private var color: Color {
        switch commission.status {
        case .paid, .available: .green
        case .pending, .approved: .orange
        case .reversed: .secondary
        }
    }

    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(verbatim: productName ?? commission.sku ?? "—").font(.subheadline.weight(.semibold))
                Text(verbatim: commission.status == .pending
                     ? L("wallet.unlocks", Format.date(commission.coolingOffUntil))
                     : Format.relative(commission.earnedAt))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            VStack(alignment: .trailing, spacing: 4) {
                Text(verbatim: Format.sen(commission.commissionSen)).font(.subheadline.weight(.semibold).monospacedDigit())
                StatusBadge(titleKey: commission.status.titleKey, color: color)
            }
        }
        .card(padding: 14)
    }
}
