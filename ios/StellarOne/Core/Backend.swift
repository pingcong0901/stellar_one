import Foundation

/// Typed access to the Stellar One `so_*` tables. Every query runs with the user's JWT, so
/// row-level security scopes the rows per role (customer: own rows; agent: own + assigned
/// customers; admin: everything). Amounts and order / commission status are never written here:
/// they are server-managed (so_create_order / stripe-webhook).
struct Backend {
    let api: SupabaseAPI

    private static let decoder: JSONDecoder = {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .custom { decoder in
            let container = try decoder.singleValueContainer()
            let raw = try container.decode(String.self)
            if let date = Backend.parseDate(raw) { return date }
            throw DecodingError.dataCorruptedError(in: container, debugDescription: "bad date \(raw)")
        }
        return decoder
    }()

    /// PostgREST timestamps ("2026-12-22T10:00:00.123456+00:00") and dates ("2026-12-22").
    static func parseDate(_ raw: String) -> Date? {
        let full = ISO8601DateFormatter()
        full.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        if let date = full.date(from: raw) { return date }
        let plain = ISO8601DateFormatter()
        plain.formatOptions = [.withInternetDateTime]
        if let date = plain.date(from: raw) { return date }
        let day = ISO8601DateFormatter()
        day.formatOptions = [.withFullDate]
        return day.date(from: String(raw.prefix(10)))
    }

    private func rows<T: Decodable>(_ type: T.Type, _ table: String, _ query: [String: String]) async throws -> [T] {
        let data = try await api.select(table, query)
        return try Backend.decoder.decode([T].self, from: data)
    }

    private static var nowISO: String { ISO8601DateFormatter().string(from: .now) }

    // MARK: Profile

    struct Me { let role: Role; let name: String; let phone: String }

    func me(userId: String) async throws -> Me? {
        struct Row: Decodable { let role: String?; let full_name: String?; let phone: String? }
        guard let row = try await rows(Row.self, "so_profiles", ["select": "role,full_name,phone", "id": "eq.\(userId)"]).first else { return nil }
        return Me(role: Role(server: row.role), name: row.full_name ?? "", phone: row.phone ?? "")
    }

    func updateProfile(userId: String, name: String, phone: String) async throws {
        try await api.update("so_profiles", ["id": "eq.\(userId)"], ["full_name": String(name.prefix(100)), "phone": String(phone.prefix(32))])
    }

    // MARK: Catalog

    private struct ProductRow: Decodable {
        let sku: String
        let category: String
        let name_zh: String, name_en: String, name_ms: String
        let summary_zh: String?, summary_en: String?, summary_ms: String?
        let delivery_zh: String?, delivery_en: String?, delivery_ms: String?
        let price_sen: Int
        let billing_type: String?
        let deposit_ratio: Double?
        let stock: Int?
        let sold_count: Int?
        let rank: Int?
        let is_active: Bool?
        let cover_url: String?
        let published_at: Date?

        var product: Product {
            Product(
                id: sku,
                names: Localized(zh: name_zh, en: name_en, ms: name_ms),
                category: ProductCategory(rawValue: category) ?? .service,
                priceSen: price_sen,
                depositRatio: deposit_ratio ?? 1,
                yearly: billing_type == "yearly",
                summaries: Localized(zh: summary_zh ?? "", en: summary_en ?? "", ms: summary_ms ?? ""),
                deliveries: Localized(zh: delivery_zh ?? "", en: delivery_en ?? "", ms: delivery_ms ?? ""),
                commissionRate: nil,
                stock: stock,
                sold: sold_count ?? 0,
                listedAt: published_at ?? .now,
                rank: rank ?? 100,
                isActive: is_active ?? true,
                coverURL: cover_url.flatMap(URL.init(string:))
            )
        }
    }

    func products(includeInactive: Bool) async throws -> [Product] {
        var query = ["select": "*", "order": "rank.asc"]
        if !includeInactive { query["is_active"] = "eq.true" }
        return try await rows(ProductRow.self, "so_products", query).map(\.product)
    }

    /// sku → commission rate; RLS only returns rows to agents and admins.
    func commissionRates() async throws -> [String: Double] {
        struct Row: Decodable { let sku: String; let commission_rate: Double }
        let list = try await rows(Row.self, "so_product_commissions", ["select": "sku,commission_rate"])
        return Dictionary(list.map { ($0.sku, $0.commission_rate) }, uniquingKeysWith: { a, _ in a })
    }

    func banners() async throws -> [AdBanner] {
        struct Row: Decodable {
            let id: String
            let image_url: String
            let title_zh: String?, title_en: String?, title_ms: String?
            let target_type: String?
            let target_value: String?
        }
        return try await rows(Row.self, "so_banners", ["select": "*", "is_active": "eq.true", "order": "rank.asc"]).map { row in
            let value = row.target_value ?? ""
            var target: AdTarget?
            switch row.target_type {
            case "product": if !value.isEmpty { target = AdTarget.product(value) }
            case "custom": target = AdTarget.tab(.custom)
            case "category": target = AdTarget.tab(.shop)
            case "url": if value.hasPrefix("https://"), let url = URL(string: value) { target = AdTarget.link(url) }
            default: break
            }
            return AdBanner(
                id: row.id,
                titles: Localized(zh: row.title_zh ?? "", en: row.title_en ?? "", ms: row.title_ms ?? ""),
                imageURL: URL(string: row.image_url),
                target: target
            )
        }
    }

    /// Admin only (RLS).
    func saveProduct(_ product: Product, isNew: Bool) async throws {
        var body: [String: Any] = [
            "category": product.category.rawValue,
            "name_zh": product.names.zh,
            "name_en": product.names.en,
            "name_ms": product.names.ms,
            "price_sen": product.priceSen,
            "deposit_ratio": product.depositRatio,
            "stock": product.stock.map { $0 as Any } ?? NSNull(),
            "is_active": product.isActive,
        ]
        if isNew {
            body["sku"] = product.id
            body["rank"] = product.rank
            try await api.insert("so_products", body)
        } else {
            try await api.update("so_products", ["sku": "eq.\(product.id)"], body)
        }
        if let rate = product.commissionRate {
            try await api.insert("so_product_commissions", ["sku": product.id, "commission_rate": rate] as [String: Any], upsertOn: "sku")
        }
    }

    // MARK: Cart & favourites (own rows only)

    func cart() async throws -> [String: Int] {
        struct Row: Decodable { let sku: String; let quantity: Int }
        let list = try await rows(Row.self, "so_cart_items", ["select": "sku,quantity"])
        return Dictionary(list.map { ($0.sku, $0.quantity) }, uniquingKeysWith: { a, _ in a })
    }

    func setCartQuantity(userId: String, sku: String, quantity: Int) async throws {
        if quantity > 0 {
            try await api.insert("so_cart_items", ["user_id": userId, "sku": sku, "quantity": min(quantity, 99)] as [String: Any], upsertOn: "user_id,sku")
        } else {
            try await api.delete("so_cart_items", ["sku": "eq.\(sku)"])
        }
    }

    func clearCart(userId: String) async throws {
        try await api.delete("so_cart_items", ["user_id": "eq.\(userId)"])
    }

    func favorites() async throws -> Set<String> {
        struct Row: Decodable { let sku: String }
        return Set(try await rows(Row.self, "so_favorites", ["select": "sku"]).map(\.sku))
    }

    func setFavorite(userId: String, sku: String, favorite: Bool) async throws {
        if favorite {
            try await api.insert("so_favorites", ["user_id": userId, "sku": sku], upsertOn: "user_id,sku")
        } else {
            try await api.delete("so_favorites", ["sku": "eq.\(sku)"])
        }
    }

    // MARK: Orders & invoices

    func orders() async throws -> [Order] {
        struct Item: Decodable {
            let sku: String
            let name_snapshot: [String: String]?
            let quantity: Int
            let unit_price_sen: Int
        }
        struct Row: Decodable {
            let id: String
            let order_no: String
            let status: String
            let payment_stage: String
            let contract_total_sen: Int
            let amount_due_sen: Int
            let amount_paid_sen: Int
            let created_at: Date
            let so_order_items: [Item]?
        }
        let query = [
            "select": "id,order_no,status,payment_stage,contract_total_sen,amount_due_sen,amount_paid_sen,created_at,so_order_items(sku,name_snapshot,quantity,unit_price_sen)",
            "order": "created_at.desc",
            "limit": "100",
        ]
        return try await rows(Row.self, "so_orders", query).map { row in
            Order(
                id: row.id,
                orderNo: row.order_no,
                status: OrderStatus(rawValue: row.status) ?? .pendingPayment,
                paymentStage: row.payment_stage,
                contractTotalSen: row.contract_total_sen,
                amountDueSen: row.amount_due_sen,
                amountPaidSen: row.amount_paid_sen,
                createdAt: row.created_at,
                items: (row.so_order_items ?? []).map { item in
                    let names = item.name_snapshot ?? [:]
                    return OrderItem(
                        sku: item.sku,
                        names: Localized(zh: names["zh"] ?? "", en: names["en"] ?? item.sku, ms: names["ms"] ?? ""),
                        quantity: item.quantity,
                        unitPriceSen: item.unit_price_sen
                    )
                }
            )
        }
    }

    func invoices() async throws -> [Invoice] {
        struct Row: Decodable {
            let id: String
            let invoice_no: String
            let order_id: String
            let total_paid_sen: Int
            let payment_stage: String
            let status: String
            let issuer_name: String
            let issuer_reg_no: String
            let issued_at: Date
            let issuer_email: String?
            let subtotal_excl_tax_sen: Int?
            let tax_rate: Double?
            let tax_amount_myr: Double?
            let is_tax_inclusive: Bool?
        }
        return try await rows(Row.self, "so_invoices", ["select": "*", "order": "issued_at.desc", "limit": "100"]).map {
            Invoice(id: $0.id, invoiceNo: $0.invoice_no, orderId: $0.order_id, totalPaidSen: $0.total_paid_sen,
                    paymentStage: $0.payment_stage, status: $0.status, issuerName: $0.issuer_name,
                    issuerRegNo: $0.issuer_reg_no, issuedAt: $0.issued_at,
                    issuerEmail: $0.issuer_email ?? AppConfig.supportEmail,
                    subtotalExclTaxSen: $0.subtotal_excl_tax_sen ?? $0.total_paid_sen,
                    taxRate: $0.tax_rate ?? 0,
                    taxAmountSen: Int((($0.tax_amount_myr ?? 0) * 100).rounded()),
                    isTaxInclusive: $0.is_tax_inclusive ?? true)
        }
    }

    // MARK: Custom requests

    func featureGroups() async throws -> [FeatureGroup] {
        struct Row: Decodable {
            let code: String
            let service_type: String
            let symbol: String?
            let name_zh: String, name_en: String, name_ms: String
        }
        let query = ["select": "code,service_type,symbol,name_zh,name_en,name_ms", "is_active": "eq.true", "order": "rank.asc"]
        return try await rows(Row.self, "so_custom_feature_groups", query).map {
            FeatureGroup(code: $0.code, serviceType: ServiceType(rawValue: $0.service_type) ?? .system,
                         symbol: $0.symbol ?? "square.grid.2x2",
                         name: Localized(zh: $0.name_zh, en: $0.name_en, ms: $0.name_ms))
        }
    }

    func features() async throws -> [CustomFeature] {
        struct Row: Decodable {
            let code: String
            let group_code: String
            let service_type: String
            let unit: String
            let is_from: Bool
            let price_sen: Int
            let name_zh: String, name_en: String, name_ms: String
            let desc_zh: String, desc_en: String, desc_ms: String
        }
        let query = ["select": "*", "is_active": "eq.true", "order": "group_code.asc,rank.asc"]
        return try await rows(Row.self, "so_custom_features", query).map {
            CustomFeature(code: $0.code, groupCode: $0.group_code,
                          serviceType: ServiceType(rawValue: $0.service_type) ?? .system,
                          unit: FeatureUnit(rawValue: $0.unit) ?? .once, isFrom: $0.is_from, priceSen: $0.price_sen,
                          name: Localized(zh: $0.name_zh, en: $0.name_en, ms: $0.name_ms),
                          description: Localized(zh: $0.desc_zh, en: $0.desc_en, ms: $0.desc_ms))
        }
    }

    func requests() async throws -> [CustomRequest] {
        struct Item: Decodable {
            let code: String
            let qty: Int?
            let name_zh: String?, name_en: String?, name_ms: String?
        }
        struct Row: Decodable {
            let id: String
            let title: String
            let service_type: String
            let budget_range: String?
            let budget_min_sen: Int64?
            let budget_max_sen: Int64?
            let status: String
            let created_at: Date
            let items: [Item]?
        }
        let query = ["select": "id,title,service_type,budget_range,budget_min_sen,budget_max_sen,status,created_at,items", "order": "created_at.desc", "limit": "200"]
        return try await rows(Row.self, "so_custom_requests", query).map { row in
            CustomRequest(id: row.id, title: row.title, client: nil, agent: nil,
                          type: ServiceType(rawValue: row.service_type) ?? .app, budget: Self.budgetText(min: row.budget_min_sen, max: row.budget_max_sen) ?? row.budget_range ?? "",
                          status: RequestStatus(rawValue: row.status) ?? .new, date: row.created_at,
                          items: (row.items ?? []).map {
                              RequestItem(code: $0.code, qty: $0.qty ?? 1,
                                          name: Localized(zh: $0.name_zh ?? "", en: $0.name_en ?? "", ms: $0.name_ms ?? ""))
                          })
        }
    }

    /// "RM 5,000 – RM 15,000"; one-sided ranges show "≥" / "≤".
    static func budgetText(min: Int64?, max: Int64?) -> String? {
        let fmt = { (sen: Int64) in Format.money(Double(sen) / 100) }
        switch (min, max) {
        case let (lo?, hi?): return "\(fmt(lo)) – \(fmt(hi))"
        case let (lo?, nil): return "≥ \(fmt(lo))"
        case let (nil, hi?): return "≤ \(fmt(hi))"
        default: return nil
        }
    }

    /// Customers submit for themselves (agent_id left empty: the so_custom_requests_fill_agent trigger
    /// attaches their assigned agent); agents submit for an assigned customer. The insert policy enforces both.
    /// Only feature codes and quantities are sent: the so_custom_requests_price trigger rebuilds the snapshot,
    /// service type and reference prices from so_custom_features.
    func submitRequest(userId: String, role: Role, customerId: String?, title: String,
                       type: ServiceType, items: [(code: String, qty: Int)], timeline: Timeline?,
                       budgetMin: Int? = nil, budgetMax: Int? = nil, details: String) async throws {
        var body: [String: Any] = [
            "submitted_by": userId,
            "customer_id": (role == .agent ? customerId : userId).map { $0 as Any } ?? NSNull(),
            "agent_id": role == .agent ? (userId as Any) : (NSNull() as Any),
            "title": String(title.prefix(200)),
            "service_type": type.rawValue,
            "description": String(details.prefix(8000)),
            "source": "form",
            "items": items.map { ["code": $0.code, "qty": $0.qty] as [String: Any] },
        ]
        if let timeline { body["timeline"] = timeline.rawValue }
        if let budgetMin { body["budget_min_sen"] = Int64(budgetMin) * 100 }
        if let budgetMax { body["budget_max_sen"] = Int64(budgetMax) * 100 }
        try await api.insert("so_custom_requests", body)
    }

    /// Admin only (RLS).
    func setRequestStatus(id: String, status: RequestStatus) async throws {
        try await api.update("so_custom_requests", ["id": "eq.\(id)"], ["status": status.rawValue])
    }


    // MARK: Projects

    func projects() async throws -> [Project] {
        struct Row: Decodable {
            let id: String
            let name: String
            let contract_total_sen: Int?
            let stage: String
            let progress: Double
            let status: String
            let start_date: Date?
            let due_date: Date?
            let version: String?
            let order_id: String?
        }
        let query = ["select": "id,name,contract_total_sen,stage,progress,status,start_date,due_date,version,order_id", "order": "created_at.desc", "limit": "200"]
        return try await rows(Row.self, "so_projects", query).map { row in
            Project(
                id: row.id,
                name: row.name,
                client: nil,
                agent: nil,
                manager: nil,
                value: Double(row.contract_total_sen ?? 0) / 100,
                stage: Backend.stage(row.stage),
                progress: row.progress,
                status: ProjectStatus(rawValue: row.status) ?? .inProgress,
                due: row.due_date,
                start: row.start_date,
                orderId: row.order_id,
                version: row.version ?? "—"
            )
        }
    }

    private static func stage(_ code: String) -> ProjectStage {
        switch code {
        case "design": .design
        case "development": .development
        case "testing": .testing
        case "launch": .launch
        default: .discovery
        }
    }

    // MARK: Agent

    func commissions() async throws -> [Commission] {
        struct Row: Decodable {
            let id: String
            let source_id: String
            let sku: String?
            let commission_sen: Int
            let status: String
            let earned_at: Date
            let cooling_off_until: Date
        }
        let query = ["select": "id,source_id,sku,commission_sen,status,earned_at,cooling_off_until", "order": "earned_at.desc", "limit": "200"]
        return try await rows(Row.self, "so_commissions", query).map {
            Commission(id: $0.id, sourceId: $0.source_id, sku: $0.sku, commissionSen: $0.commission_sen,
                       status: CommissionStatus(rawValue: $0.status) ?? .pending, earnedAt: $0.earned_at, coolingOffUntil: $0.cooling_off_until)
        }
    }

    func commissionBalance(userId: String) async throws -> CommissionBalance {
        struct Row: Decodable {
            let pending_sen: Int, available_sen: Int, approved_sen: Int, paid_sen: Int
            let payout_threshold_sen: Int
            let can_request_payout: Bool
        }
        guard let row = try await rows(Row.self, "so_agent_commission_balances", ["select": "*", "agent_id": "eq.\(userId)"]).first else {
            return CommissionBalance()
        }
        return CommissionBalance(pendingSen: row.pending_sen, availableSen: row.available_sen, approvedSen: row.approved_sen,
                                 paidSen: row.paid_sen, thresholdSen: row.payout_threshold_sen, canRequestPayout: row.can_request_payout)
    }

    func referralCode(userId: String) async throws -> String? {
        struct Row: Decodable { let referral_code: String }
        return try await rows(Row.self, "so_agent_profiles", ["select": "referral_code", "agent_id": "eq.\(userId)"]).first?.referral_code
    }

    func agentCustomerIds(userId: String) async throws -> [String] {
        struct Row: Decodable { let customer_id: String }
        return try await rows(Row.self, "so_agent_customers", ["select": "customer_id", "agent_id": "eq.\(userId)"]).map(\.customer_id)
    }

    /// Names of assigned customers (RLS: so_profiles_select_agent_customers).
    func profileNames(_ ids: [String]) async throws -> [String: String] {
        guard !ids.isEmpty else { return [:] }
        struct Row: Decodable { let id: String; let full_name: String? }
        let list = try await rows(Row.self, "so_profiles", ["select": "id,full_name", "id": "in.(\(ids.joined(separator: ",")))"])
        var names: [String: String] = [:]
        for row in list {
            if let name = row.full_name, !name.isEmpty { names[row.id] = name }
        }
        return names
    }

    func leads() async throws -> [Lead] {
        struct Row: Decodable { let id: String; let company: String?; let contact_name: String?; let status: String }
        return try await rows(Row.self, "so_leads", ["select": "id,company,contact_name,status", "order": "created_at.desc", "limit": "100"]).map {
            Lead(id: $0.id, name: $0.contact_name ?? "", company: $0.company ?? "", temperature: LeadTemperature(rawValue: $0.status) ?? .new)
        }
    }

    // MARK: Admin

    func approvals() async throws -> [Approval] {
        struct Row: Decodable { let id: String; let kind: String; let payload: [String: JSONValue]?; let note: String? }
        let query = ["select": "id,kind,payload,note", "status": "eq.pending", "order": "created_at.desc", "limit": "50"]
        return try await rows(Row.self, "so_approvals", query).map { row in
            let subject = row.payload?["subject"]?.string ?? row.note ?? String(row.id.prefix(8))
            return Approval(id: row.id, kind: ApprovalKind(rawValue: row.kind) ?? .other, subject: subject)
        }
    }

    /// Records the decision only; follow-up actions (role change, payout, refund) stay with finance / admin tools.
    func decideApproval(id: String, userId: String, approve: Bool) async throws {
        try await api.update("so_approvals", ["id": "eq.\(id)", "status": "eq.pending"],
                             ["status": approve ? "approved" : "rejected", "decided_by": userId, "decided_at": Backend.nowISO])
    }

    func agentCount() async throws -> Int {
        struct Row: Decodable { let agent_id: String }
        return try await rows(Row.self, "so_agent_profiles", ["select": "agent_id", "status": "eq.active"]).count
    }

    // MARK: Notifications

    func notifications() async throws -> [AppNotification] {
        struct Row: Decodable {
            let id: String
            let type: String
            let title_key: String
            let body_key: String?
            let params: [String: JSONValue]?
            let is_read: Bool
            let created_at: Date
        }
        return try await rows(Row.self, "so_notifications", ["select": "*", "order": "created_at.desc", "limit": "50"]).map { row in
            let orderNo = row.params?["order_no"]?.string ?? ""
            let amount = row.params?["amount_sen"]?.int.map(Format.sen) ?? ""
            let symbol = row.type.hasPrefix("commission") ? "banknote"
                : row.type.contains("fail") ? "exclamationmark.circle"
                : row.type.contains("refund") ? "arrow.uturn.backward.circle" : "bag"
            return AppNotification(id: row.id, symbol: symbol, titleKey: row.title_key, bodyKey: row.body_key,
                                   args: [orderNo, amount], date: row.created_at, isRead: row.is_read)
        }
    }

    func markRead(_ ids: [String]) async throws {
        guard !ids.isEmpty else { return }
        try await api.update("so_notifications", ["id": "in.(\(ids.joined(separator: ",")))"],
                             ["is_read": true, "read_at": Backend.nowISO])
    }

    // MARK: Account

    enum DeleteResult { case deleted, agentHasUnsettledCommissions, failed }

    func deleteAccount() async -> DeleteResult {
        guard let result = try? await api.invoke("delete-account", body: ["confirm": "DELETE"]) else { return .failed }
        if (200..<300).contains(result.status) { return .deleted }
        let code = ((try? JSONSerialization.jsonObject(with: result.data)) as? [String: Any])?["error"] as? String
        return code == "agent_has_unsettled_commissions" ? .agentHasUnsettledCommissions : .failed
    }
}

/// Loosely-typed JSON for jsonb columns (payload / params).
enum JSONValue: Decodable, Hashable {
    case string(String), number(Double), bool(Bool), null, other

    init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        if container.decodeNil() { self = .null }
        else if let value = try? container.decode(String.self) { self = .string(value) }
        else if let value = try? container.decode(Double.self) { self = .number(value) }
        else if let value = try? container.decode(Bool.self) { self = .bool(value) }
        else { self = .other }
    }

    var string: String? {
        switch self {
        case .string(let value): value
        case .number(let value): String(Int(value))
        default: nil
        }
    }

    var int: Int? {
        if case .number(let value) = self { return Int(value) }
        return nil
    }
}
