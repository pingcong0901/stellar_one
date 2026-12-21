import SwiftUI

/// Admin-only sheet to create or edit a so_products row (RLS: admin only).
/// Collection rule follows the catalog policy: RM3,000 and below = full payment,
/// RM3,888 and above = 50% deposit; prices in between are rejected.
struct ProductEditor: View {
    @Environment(AppState.self) private var app
    @Environment(\.dismiss) private var dismiss
    let original: Product?

    @State private var sku = ""
    @State private var nameZh = ""
    @State private var nameEn = ""
    @State private var nameMs = ""
    @State private var category: ProductCategory = .website
    @State private var priceRM = ""
    @State private var ratePercent = ""
    @State private var stock = ""
    @State private var isActive = true
    @State private var saving = false
    @State private var failed = false

    private var priceSen: Int? { Int(priceRM).map { $0 * 100 } }
    private var priceOK: Bool { guard let sen = priceSen else { return false }; return sen > 0 && (sen <= 300_000 || sen >= 388_800) }
    private var rate: Double? { Double(ratePercent).map { $0 / 100 } }
    private var rateOK: Bool { ratePercent.isEmpty || (rate.map { (0.05...0.10).contains($0) } ?? false) }
    private var skuOK: Bool { sku.range(of: "^[A-Za-z0-9][A-Za-z0-9_-]{1,39}$", options: .regularExpression) != nil }
    private var namesOK: Bool {
        [nameZh, nameEn, nameMs].allSatisfy { !$0.trimmingCharacters(in: .whitespaces).isEmpty && !$0.contains("起") }
    }
    private var canSave: Bool { !saving && skuOK && namesOK && priceOK && rateOK }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    if original == nil {
                        TextField("shop.sku", text: $sku)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                    }
                    TextField(text: $nameZh) { Text(verbatim: L("shop.name") + " · 中文") }
                    TextField(text: $nameEn) { Text(verbatim: L("shop.name") + " · English") }
                    TextField(text: $nameMs) { Text(verbatim: L("shop.name") + " · Melayu") }
                    Picker("shop.category", selection: $category) {
                        ForEach(ProductCategory.allCases) { item in
                            Label(LocalizedStringKey(item.titleKey), systemImage: item.symbol).tag(item)
                        }
                    }
                } footer: {
                    if failed { Text("common.error").foregroundStyle(.red) }
                }
                .listRowBackground(Palette.surface)

                Section {
                    TextField("shop.price", text: $priceRM)
                        .keyboardType(.numberPad)
                    TextField("shop.commission_rate", text: $ratePercent)
                        .keyboardType(.decimalPad)
                    TextField("shop.stock_field", text: $stock)
                        .keyboardType(.numberPad)
                    Toggle(isOn: $isActive) { Text(key: isActive ? "shop.listed" : "shop.unlisted") }
                } footer: {
                    if let sen = priceSen, priceOK {
                        Text(key: sen >= 388_800 ? "shop.pay_deposit" : "shop.pay_full")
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
                        .disabled(!canSave)
                }
            }
            .onAppear(perform: load)
        }
        .presentationDetents([.large])
    }

    private func load() {
        guard let original else { return }
        sku = original.id
        nameZh = original.names.zh
        nameEn = original.names.en
        nameMs = original.names.ms
        category = original.category
        priceRM = String(original.priceSen / 100)
        ratePercent = original.commissionRate.map { String(format: "%g", $0 * 100) } ?? ""
        stock = original.stock.map(String.init) ?? ""
        isActive = original.isActive
    }

    private func save() {
        guard let sen = priceSen else { return }
        var product = original ?? Product(id: sku, names: .same(""), category: category, priceSen: sen)
        product.names = Localized(zh: nameZh.trimmingCharacters(in: .whitespaces),
                                  en: nameEn.trimmingCharacters(in: .whitespaces),
                                  ms: nameMs.trimmingCharacters(in: .whitespaces))
        product.category = category
        product.priceSen = sen
        product.depositRatio = sen >= 388_800 ? 0.5 : 1
        product.commissionRate = rate
        product.stock = Int(stock)
        product.isActive = isActive
        saving = true
        failed = false
        Task {
            let ok = await app.saveProduct(product, isNew: original == nil)
            saving = false
            if ok { dismiss() } else { failed = true }
        }
    }
}
