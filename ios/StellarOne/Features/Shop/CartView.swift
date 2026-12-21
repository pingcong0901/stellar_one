import StripePaymentSheet
import SwiftUI
import UIKit

struct CartView: View {
    @Environment(AppState.self) private var app
    @Environment(\.dismiss) private var dismiss
    @State private var orderPlaced = false
    @State private var preparing = false
    @State private var errorKey: String?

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
                                        Text(verbatim: Format.sen(line.product.priceSen))
                                            .font(.footnote.monospacedDigit())
                                            .foregroundStyle(.secondary)
                                        Text(key: line.product.isDeposit ? "shop.pay_deposit" : "shop.pay_full")
                                            .font(.caption2)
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
                            Text(verbatim: Format.sen(app.cartTotalSen))
                                .font(.headline.monospacedDigit())
                        }
                        if app.cartDueNowSen != app.cartTotalSen {
                            HStack {
                                Text("shop.due_now").foregroundStyle(.secondary)
                                Spacer()
                                Text(verbatim: Format.sen(app.cartDueNowSen))
                                    .font(.title3.weight(.bold).monospacedDigit())
                            }
                        }
                        Text("shop.tax_note")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                            .frame(maxWidth: .infinity, alignment: .leading)
                        Button {
                            Task { await pay() }
                        } label: {
                            HStack(spacing: 8) {
                                if preparing {
                                    ProgressView().tint(Palette.inkContrast)
                                } else {
                                    Image(systemName: "lock.fill")
                                }
                                Text(key: preparing ? "pay.preparing" : "shop.checkout")
                            }
                        }
                        .buttonStyle(.primaryCapsule)
                        .disabled(preparing)
                        Text("pay.secure")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                    .padding(Metrics.screenPadding)
                    .background(.bar)
                }
            }
            .alert(
                Text(verbatim: errorKey.map { L($0) } ?? ""),
                isPresented: Binding(get: { errorKey != nil }, set: { if !$0 { errorKey = nil } })
            ) {
                Button { errorKey = nil } label: { Text("common.done") }
            }
            .sensoryFeedback(.success, trigger: orderPlaced)
            .alert(Text("shop.order_placed"), isPresented: $orderPlaced) {
                Button { dismiss() } label: { Text("common.done") }
            }
        }
    }
}

extension CartView {
    @MainActor
    private func pay() async {
        preparing = true
        defer { preparing = false }
        do {
            let session = try await Payments.createSession(api: app.api, lines: app.cartLines)
            guard let presenter = UIApplication.shared.topViewController else { return }
            // Stripe's native payment sheet (cards, FPX, GrabPay… as enabled in the Dashboard).
            Payments.paymentSheet(for: session).present(from: presenter) { result in
                switch result {
                case .completed:
                    app.checkout()
                    orderPlaced = true
                case .failed:
                    errorKey = "pay.failed"
                case .canceled:
                    break
                }
            }
        } catch let failure as Payments.Failure {
            errorKey = failure.messageKey
        } catch {
            errorKey = "pay.failed"
        }
    }
}

extension UIApplication {
    /// The view controller currently on top (the cart itself is presented as a sheet).
    var topViewController: UIViewController? {
        let window = connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .flatMap(\.windows)
            .first(where: \.isKeyWindow)
        var top = window?.rootViewController
        while let presented = top?.presentedViewController { top = presented }
        return top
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
