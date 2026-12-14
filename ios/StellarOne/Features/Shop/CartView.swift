import SwiftUI

struct CartView: View {
    @Environment(AppState.self) private var app
    @Environment(\.dismiss) private var dismiss
    @State private var orderPlaced = false

    var body: some View {
        NavigationStack {
            Group {
                if app.cartLines.isEmpty {
                    ContentUnavailableView(LocalizedStringKey("shop.cart_empty"), systemImage: "bag")
                } else {
                    List {
                        Section {
                            ForEach(app.cartLines) { line in
                                HStack(spacing: 12) {
                                    Image(systemName: line.product.symbol)
                                        .frame(width: 48, height: 48)
                                        .background(Circle().fill(Palette.background))
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(verbatim: line.product.name).font(.subheadline.weight(.semibold))
                                        Text(verbatim: Format.money(line.product.price))
                                            .font(.footnote.monospacedDigit())
                                            .foregroundStyle(.secondary)
                                    }
                                    Spacer()
                                    QuantityStepper(quantity: line.quantity) { newValue in
                                        withAnimation { app.setQuantity(newValue, for: line.product) }
                                    }
                                }
                            }
                        }
                        .listRowBackground(Palette.surface)
                    }
                    .monochromeList()
                }
            }
            .pageBackground()
            .navigationTitle(Text("shop.cart"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button { dismiss() } label: { Image(systemName: "xmark") }
                        .accessibilityLabel(Text("common.close"))
                }
            }
            .safeAreaInset(edge: .bottom) {
                if !app.cartLines.isEmpty {
                    VStack(spacing: 12) {
                        HStack {
                            Text("shop.total").foregroundStyle(.secondary)
                            Spacer()
                            Text(verbatim: Format.money(app.cartTotal))
                                .font(.title3.weight(.bold).monospacedDigit())
                        }
                        Button {
                            app.checkout()
                            orderPlaced = true
                        } label: {
                            Text("shop.checkout")
                        }
                        .buttonStyle(.primaryCapsule)
                    }
                    .padding(Metrics.screenPadding)
                    .background(.bar)
                }
            }
            .sensoryFeedback(.success, trigger: orderPlaced)
            .alert(Text("shop.order_placed"), isPresented: $orderPlaced) {
                Button { dismiss() } label: { Text("common.done") }
            }
        }
    }
}

/// Compact capsule stepper with circular − / + buttons.
struct QuantityStepper: View {
    let quantity: Int
    let onChange: (Int) -> Void

    var body: some View {
        HStack(spacing: 4) {
            Button { onChange(quantity - 1) } label: { Image(systemName: "minus") }
                .buttonStyle(.circleIcon(size: 30))
            Text(verbatim: "\(quantity)")
                .font(.subheadline.weight(.semibold).monospacedDigit())
                .frame(minWidth: 24)
            Button { onChange(quantity + 1) } label: { Image(systemName: "plus") }
                .buttonStyle(.circleIcon(size: 30, filled: true))
        }
        .padding(3)
        .background(Capsule().fill(Palette.background))
    }
}
