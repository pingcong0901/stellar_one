import SwiftUI

struct ShopView: View {
    @Environment(AppState.self) private var app
    @State private var query = ""
    @State private var category: ProductCategory?
    @State private var sort: ProductSort = .featured
    @State private var showCart = false
    @State private var showNewProduct = false

    private let columns = [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)]

    private var filtered: [Product] {
        sort.sorted(app.products.filter { product in
            (category == nil || product.category == category) &&
            (query.isEmpty || product.name.localizedCaseInsensitiveContains(query))
        })
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    // Filter bar: categories + sort
                    HStack(spacing: 8) {
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 8) {
                                Chip(titleKey: "common.all", isSelected: category == nil) { category = nil }
                                ForEach(ProductCategory.allCases) { item in
                                    Chip(titleKey: item.titleKey, symbol: item.symbol, isSelected: category == item) {
                                        category = item
                                    }
                                }
                            }
                            .padding(.leading, Metrics.screenPadding)
                        }
                        sortMenu
                            .padding(.trailing, Metrics.screenPadding)
                    }

                    if filtered.isEmpty {
                        ContentUnavailableView(LocalizedStringKey("shop.empty"), systemImage: "magnifyingglass")
                            .padding(.top, 60)
                    } else {
                        LazyVGrid(columns: columns, spacing: 12) {
                            ForEach(filtered) { product in
                                NavigationLink(value: product) {
                                    ProductCard(product: product)
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        .padding(.horizontal, Metrics.screenPadding)
                    }
                }
                .padding(.bottom, 32)
            }
            .pageBackground()
            .navigationTitle(Text("tab.shop"))
            .navigationBarTitleDisplayMode(.inline)
            .searchable(text: $query, placement: .navigationBarDrawer(displayMode: .always), prompt: Text("shop.search_prompt"))
            .animation(.snappy, value: sort)
            .toolbar { toolbar }
            .sheet(isPresented: $showCart) { CartView() }
            .sheet(isPresented: $showNewProduct) { ProductEditor(original: nil) }
            .appDestinations()
        }
    }

    /// Sort filter: recommended, best selling, newest, price high→low, low→high.
    private var sortMenu: some View {
        Menu {
            Picker(selection: $sort) {
                ForEach(ProductSort.allCases) { option in
                    Label(LocalizedStringKey(option.titleKey), systemImage: option.symbol).tag(option)
                }
            } label: {
                EmptyView()
            }
            .pickerStyle(.inline)
        } label: {
            Image(systemName: "line.3.horizontal.decrease")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(sort == .featured ? Palette.ink : Palette.inkContrast)
                .frame(width: 36, height: 36)
                .background(Circle().fill(sort == .featured ? Palette.control : Palette.ink))
        }
        .accessibilityLabel(Text(key: sort.titleKey))
    }

    @ToolbarContentBuilder
    private var toolbar: some ToolbarContent {
        ToolbarItem(placement: .topBarTrailing) {
            switch app.currentRole {
            case .customer:
                Button { showCart = true } label: {
                    Image(systemName: "bag")
                        .overlay(alignment: .topTrailing) {
                            if app.cartCount > 0 {
                                Text(verbatim: "\(app.cartCount)")
                                    .font(.caption2.weight(.bold))
                                    .foregroundStyle(Palette.inkContrast)
                                    .frame(minWidth: 16, minHeight: 16)
                                    .background(Circle().fill(Palette.ink))
                                    .offset(x: 9, y: -9)
                            }
                        }
                }
                .accessibilityLabel(Text("shop.cart"))
            case .agent:
                ShareLink(item: AppConfig.catalogURL) {
                    Image(systemName: "square.and.arrow.up")
                }
                .accessibilityLabel(Text("home.share_catalog"))
            case .admin:
                Button { showNewProduct = true } label: {
                    Image(systemName: "plus")
                }
                .accessibilityLabel(Text("shop.new_product"))
            }
        }
    }
}

struct ProductCard: View {
    @Environment(AppState.self) private var app
    let product: Product

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            ProductArtwork(symbol: product.symbol, height: 120)
            VStack(alignment: .leading, spacing: 4) {
                Text(key: product.category.titleKey)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Text(verbatim: product.name)
                    .font(.subheadline.weight(.semibold))
                    .lineLimit(1)
                Text(verbatim: Format.money(product.price))
                    .font(.subheadline.monospacedDigit())
                switch app.currentRole {
                case .agent:
                    Text(verbatim: L("shop.commission", Format.money(product.commission)))
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.green)
                case .admin:
                    Text(verbatim: L("shop.stock", product.stock))
                        .font(.caption)
                        .foregroundStyle(product.stock < 30 ? Color.orange : Color.secondary)
                case .customer:
                    Text(verbatim: L("shop.sold", product.sold))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .card(padding: 10)
        .contentShape(Rectangle())
    }
}
