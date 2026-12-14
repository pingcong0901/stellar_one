import SwiftUI

/// Admin-only sheet to create or edit a product.
struct ProductEditor: View {
    @Environment(AppState.self) private var app
    @Environment(\.dismiss) private var dismiss
    let original: Product?

    @State private var name = ""
    @State private var category: ProductCategory = .software
    @State private var price: Double = 0
    @State private var stock = 10

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("shop.name", text: $name)
                    Picker("shop.category", selection: $category) {
                        ForEach(ProductCategory.allCases) { item in
                            Label(LocalizedStringKey(item.titleKey), systemImage: item.symbol).tag(item)
                        }
                    }
                    TextField("shop.price", value: $price, format: .number)
                        .keyboardType(.decimalPad)
                    Stepper(value: $stock, in: 0...9999) {
                        Text(verbatim: L("shop.stock", stock))
                    }
                }
                .listRowBackground(Palette.surface)
            }
            .monochromeList()
            .navigationTitle(Text(key: original == nil ? "shop.new_product" : "shop.edit_product"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button { dismiss() } label: { Text("common.cancel") }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(action: save) { Text("common.save").bold() }
                        .disabled(name.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
            .onAppear(perform: load)
        }
        .presentationDetents([.medium, .large])
    }

    private func load() {
        guard let original else { return }
        name = original.name
        category = original.category
        price = original.price
        stock = original.stock
    }

    private func save() {
        var product = original ?? Product(
            id: UUID().uuidString, name: "", category: category, price: 0,
            commissionRate: 0.1, stock: 0, symbol: category.symbol, descriptionKey: "product.care.desc"
        )
        product.name = name.trimmingCharacters(in: .whitespaces)
        product.category = category
        product.price = price
        product.stock = stock
        if original == nil { product.symbol = category.symbol }
        app.upsert(product)
        dismiss()
    }
}
