import SwiftUI

struct ProductDetailView: View {
    @Environment(AppState.self) private var app
    let productID: String
    @State private var showEditor = false
    @State private var addedTrigger = 0

    private var product: Product? { app.products.first { $0.id == productID } }

    var body: some View {
        if let product {
            content(product)
        } else {
            ContentUnavailableView(LocalizedStringKey("shop.empty"), systemImage: "bag")
        }
    }

    private func content(_ product: Product) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                ProductArtwork(symbol: product.symbol, height: 280, cornerRadius: 28)
                    .overlay {
                        if let cover = product.coverURL {
                            AsyncImage(url: cover) { $0.resizable().scaledToFill() } placeholder: { Color.clear }
                                .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
                        }
                    }
                    .background(
                        RoundedRectangle(cornerRadius: 28, style: .continuous).fill(Palette.surface)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 28, style: .continuous)
                            .strokeBorder(.quaternary, lineWidth: 0.5)
                    )

                VStack(alignment: .leading, spacing: 8) {
                    StatusBadge(titleKey: product.category.titleKey)
                    Text(verbatim: Format.sen(product.priceSen) + (product.yearly ? " " + L("shop.per_year") : ""))
                        .font(.title.weight(.bold).monospacedDigit())
                    Text("shop.tax_note")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                    Text(key: product.isDeposit ? "shop.pay_deposit" : "shop.pay_full")
                        .font(.subheadline.weight(.semibold))
                    if app.currentRole == .agent {
                        Text(verbatim: L("shop.commission", product.commission.map(Format.money) ?? "—"))
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(.green)
                    }
                    if app.currentRole == .admin {
                        Text(verbatim: [
                            L("shop.sku") + " " + product.id,
                            product.stock.map { L("shop.stock", $0) },
                            L(product.isActive ? "shop.listed" : "shop.unlisted"),
                        ].compactMap { $0 }.joined(separator: " · "))
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                }

                if !product.delivery.isEmpty {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("shop.delivery").font(.headline)
                        Text(verbatim: product.delivery)
                            .foregroundStyle(.secondary)
                    }
                }

                VStack(alignment: .leading, spacing: 8) {
                    Text("shop.details").font(.headline)
                    if !product.summary.isEmpty {
                        Text(verbatim: product.summary)
                            .foregroundStyle(.secondary)
                    }
                    Text("shop.services_note")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
            }
            .padding(.horizontal, Metrics.screenPadding)
            .padding(.bottom, 24)
        }
        .pageBackground()
        .navigationTitle(Text(verbatim: product.name))
        .navigationBarTitleDisplayMode(.inline)
        .safeAreaInset(edge: .bottom) {
            actions(product)
                .padding(.horizontal, Metrics.screenPadding)
                .padding(.vertical, 12)
                .background(.bar)
        }
        .navigationDestination(isPresented: $showEditor) { ProductEditor(original: product) }
        .sensoryFeedback(.success, trigger: addedTrigger)
    }

    @ViewBuilder
    private func actions(_ product: Product) -> some View {
        switch app.currentRole {
        case .customer:
            HStack(spacing: 12) {
                Button {
                    app.toggleFavorite(product)
                } label: {
                    Image(systemName: app.favorites.contains(product.id) ? "heart.fill" : "heart")
                }
                .buttonStyle(.circleIcon(size: 52))
                .accessibilityLabel(Text("me.favorites"))

                Button {
                    app.addToCart(product)
                    addedTrigger += 1
                } label: {
                    Text(key: addedTrigger > 0 ? "shop.added" : "shop.add_to_cart")
                }
                .buttonStyle(.secondaryCapsule)

                Button {
                    app.addToCart(product)
                    app.selectedTab = .shop
                    addedTrigger += 1
                } label: {
                    Text("shop.buy_now")
                }
                .buttonStyle(.primaryCapsule)
            }
        case .agent:
            ShareLink(item: AppConfig.catalogURL, subject: Text(verbatim: product.name), message: Text(verbatim: "\(product.name) — \(Format.sen(product.priceSen))")) {
                Label(LocalizedStringKey("shop.share_with_client"), systemImage: "square.and.arrow.up")
            }
            .buttonStyle(.primaryCapsule)
        case .admin:
            Button { showEditor = true } label: {
                Label(LocalizedStringKey("shop.edit_product"), systemImage: "pencil")
            }
            .buttonStyle(.primaryCapsule)
        }
    }
}
