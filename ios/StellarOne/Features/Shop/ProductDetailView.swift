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
                    .background(
                        RoundedRectangle(cornerRadius: 28, style: .continuous).fill(Palette.surface)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 28, style: .continuous)
                            .strokeBorder(.quaternary, lineWidth: 0.5)
                    )

                VStack(alignment: .leading, spacing: 8) {
                    StatusBadge(titleKey: product.category.titleKey)
                    Text(verbatim: product.name)
                        .font(.largeTitle.weight(.bold))
                    Text(verbatim: Format.money(product.price))
                        .font(.title2.monospacedDigit())
                    if app.currentRole == .agent {
                        Text(verbatim: L("shop.commission", Format.money(product.commission)))
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(.green)
                    }
                    if app.currentRole == .admin {
                        Text(verbatim: L("shop.stock", product.stock))
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                }

                VStack(alignment: .leading, spacing: 8) {
                    Text("shop.details").font(.headline)
                    Text(key: product.descriptionKey)
                        .foregroundStyle(.secondary)
                }
            }
            .padding(.horizontal, Metrics.screenPadding)
            .padding(.bottom, 24)
        }
        .pageBackground()
        .navigationBarTitleDisplayMode(.inline)
        .safeAreaInset(edge: .bottom) {
            actions(product)
                .padding(.horizontal, Metrics.screenPadding)
                .padding(.vertical, 12)
                .background(.bar)
        }
        .sheet(isPresented: $showEditor) { ProductEditor(original: product) }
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
            ShareLink(item: AppConfig.catalogURL, subject: Text(verbatim: product.name), message: Text(key: product.descriptionKey)) {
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
