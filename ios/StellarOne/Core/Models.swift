import Foundation

// MARK: - Roles & tabs

enum Role: String, CaseIterable, Identifiable, Codable {
    case customer, agent, admin

    var id: String { rawValue }
    var titleKey: String { "role.\(rawValue)" }

    var symbol: String {
        switch self {
        case .customer: "person.fill"
        case .agent: "person.2.fill"
        case .admin: "crown.fill"
        }
    }

    /// so_profiles.role → Role (unknown values fall back to the least-privileged role).
    init(server raw: String?) {
        self = Role(rawValue: raw ?? "") ?? .customer
    }
}

/// App language used to pick the zh / en / ms column of three-language rows.
func currentLanguage() -> String {
    let code = Bundle.main.preferredLocalizations.first ?? "en"
    if code.hasPrefix("zh") { return "zh" }
    if code.hasPrefix("ms") { return "ms" }
    return "en"
}

/// A three-language text from the database (name_zh / name_en / name_ms …).
struct Localized: Hashable, Codable {
    var zh: String
    var en: String
    var ms: String

    static func same(_ value: String) -> Localized { Localized(zh: value, en: value, ms: value) }

    var current: String {
        switch currentLanguage() {
        case "zh": zh.isEmpty ? en : zh
        case "ms": ms.isEmpty ? en : ms
        default: en
        }
    }
}

enum AppTab: Hashable {
    case home, shop, custom, projects, me
}

// MARK: - Shop

/// so_product_categories.code
enum ProductCategory: String, CaseIterable, Identifiable {
    case website, system, ai, service

    var id: String { rawValue }
    var titleKey: String { "shop.cat.\(rawValue)" }

    var symbol: String {
        switch self {
        case .website: "globe"
        case .system: "server.rack"
        case .ai: "sparkles"
        case .service: "wrench.and.screwdriver"
        }
    }
}

/// A row of so_products. Prices are tax-inclusive integer sen (no "from" prices).
struct Product: Identifiable, Hashable {
    /// so_products.sku
    let id: String
    var names: Localized
    var category: ProductCategory
    var priceSen: Int
    /// 1.0 = full payment; 0.5 = 50% deposit to start (RM3,888 and above).
    var depositRatio: Double = 1
    var yearly = false
    var summaries = Localized.same("")
    var deliveries = Localized.same("")
    /// Only readable by agents and admins (so_product_commissions); nil otherwise or when not configured.
    var commissionRate: Double?
    /// nil = unlimited (services).
    var stock: Int?
    var sold: Int = 0
    var listedAt: Date = .now
    /// Editorial ranking used for "Recommended" (lower = higher).
    var rank: Int = 100
    var isActive = true
    var coverURL: URL?

    var name: String { names.current }
    var summary: String { summaries.current }
    var delivery: String { deliveries.current }
    var price: Double { Double(priceSen) / 100 }
    var symbol: String { category.symbol }
    var isDeposit: Bool { depositRatio < 1 }
    /// Amount charged at checkout for one unit (the server recomputes it; display only).
    var dueNowSen: Int { Int((Double(priceSen) * depositRatio).rounded()) }
    /// Estimated commission (tax is 0 today; the server uses the net amount actually received).
    var commission: Double? { commissionRate.map { price * $0 } }
}

enum ProductSort: String, CaseIterable, Identifiable {
    case featured, bestSelling, newest, priceHigh, priceLow
    var id: String { rawValue }

    var titleKey: String {
        switch self {
        case .featured: "sort.featured"
        case .bestSelling: "sort.best"
        case .newest: "sort.newest"
        case .priceHigh: "sort.price_desc"
        case .priceLow: "sort.price_asc"
        }
    }

    var symbol: String {
        switch self {
        case .featured: "sparkles"
        case .bestSelling: "flame"
        case .newest: "clock"
        case .priceHigh: "arrow.down"
        case .priceLow: "arrow.up"
        }
    }

    func sorted(_ products: [Product]) -> [Product] {
        switch self {
        case .featured: products.sorted { $0.rank < $1.rank }
        case .bestSelling: products.sorted { $0.sold > $1.sold }
        case .newest: products.sorted { $0.listedAt > $1.listedAt }
        case .priceHigh: products.sorted { $0.price > $1.price }
        case .priceLow: products.sorted { $0.price < $1.price }
        }
    }
}

struct CartLine: Identifiable {
    let product: Product
    let quantity: Int
    var id: String { product.id }
}

/// Budget ranges offered on the request form (also the values the AI advisor returns).

// MARK: - Custom requests

enum ServiceType: String, CaseIterable, Identifiable {
    case app, web, system, design

    var id: String { rawValue }
    var titleKey: String { "custom.type.\(rawValue)" }

    var symbol: String {
        switch self {
        case .app: "iphone"
        case .web: "globe"
        case .system: "server.rack"
        case .design: "paintpalette"
        }
    }
}

enum RequestStatus: String, CaseIterable, Identifiable {
    case new, quoting, approved, rejected
    var id: String { rawValue }
    var titleKey: String { "status.\(rawValue)" }
}

enum Timeline: String, CaseIterable, Identifiable {
    case oneMonth = "1m", threeMonths = "3m", flexible = "flex"
    var id: String { rawValue }
    var titleKey: String { "custom.timeline.\(rawValue)" }
}

struct CustomRequest: Identifiable, Hashable {
    let id: String
    var title: String
    /// Customer name when the viewer may read it (admin); nil otherwise.
    var client: String?
    var agent: String?
    var type: ServiceType
    var budget: String
    var status: RequestStatus
    var date: Date
    /// Feature snapshot priced by the server (so_price_custom_request).
    var items: [RequestItem] = []
}

// MARK: - Custom feature price list (so_custom_features)

enum FeatureUnit: String {
    case once, page, screen, video, hour, month, year

    /// Priced per piece: the customer chooses a quantity.
    var countable: Bool { self == .page || self == .screen || self == .video || self == .hour }
    /// Localized "%@ / page" format, nil for one-off prices.
    var suffixKey: String? { self == .once ? nil : "unit.\(rawValue)" }
}

struct FeatureGroup: Identifiable, Hashable {
    let code: String
    var serviceType: ServiceType
    var symbol: String
    var name: Localized
    var id: String { code }
}

struct CustomFeature: Identifiable, Hashable {
    let code: String
    var groupCode: String
    var serviceType: ServiceType
    var unit: FeatureUnit
    var isFrom: Bool
    var priceSen: Int
    var name: Localized
    var description: Localized
    var id: String { code }

    /// "RM 888 起" / "From RM 150 / page".
    var priceLabel: String {
        let amount = Format.sen(priceSen)
        let withUnit = unit.suffixKey.map { L($0, amount) } ?? amount
        return isFrom ? L("price.from", withUnit) : withUnit
    }
}

struct RequestItem: Hashable {
    let code: String
    var qty: Int
    var name: Localized
}

/// Reference totals of a selection; the server recomputes the same numbers on submit.
struct FeatureEstimate: Equatable {
    var onceSen = 0
    var monthlySen = 0
    var yearlySen = 0

    init(features: [CustomFeature], selection: [String: Int]) {
        for feature in features {
            guard let qty = selection[feature.code] else { continue }
            switch feature.unit {
            case .month: monthlySen += feature.priceSen
            case .year: yearlySen += feature.priceSen
            default: onceSen += feature.priceSen * (feature.unit.countable ? qty : 1)
            }
        }
    }
}

// MARK: - Projects

enum ProjectStage: Int, CaseIterable, Identifiable {
    case discovery, design, development, testing, launch
    var id: Int { rawValue }

    var titleKey: String {
        switch self {
        case .discovery: "projects.ms.discovery"
        case .design: "projects.ms.design"
        case .development: "projects.ms.development"
        case .testing: "projects.ms.testing"
        case .launch: "projects.ms.launch"
        }
    }
}

enum ProjectStatus: String, CaseIterable, Identifiable {
    case inProgress = "in_progress", review, completed
    var id: String { rawValue }
    var titleKey: String { "status.\(rawValue)" }
}

struct Project: Identifiable, Hashable {
    let id: String
    var name: String
    /// Names are only present when RLS lets the viewer read that profile.
    var client: String?
    var agent: String?
    var manager: String?
    var value: Double
    var stage: ProjectStage
    var progress: Double
    var status: ProjectStatus
    var due: Date?
    var start: Date?
    var orderId: String?
    var developer = "Stellar Tech Studio"
    var version = "—"
    var size = "—"
    /// Agent view: commission recorded for this project's order (so_commissions).
    var commission: Double?
    var commissionPaid = false
}

// MARK: - Agent & admin

/// so_leads.status
enum LeadTemperature: String {
    case hot = "qualified", warm = "contacted", new, converted, lost
    var titleKey: String {
        switch self {
        case .hot: "lead.hot"
        case .warm: "lead.warm"
        case .new: "status.new"
        case .converted: "lead.converted"
        case .lost: "lead.lost"
        }
    }
}

struct Lead: Identifiable, Hashable {
    let id: String
    var name: String
    var company: String
    var temperature: LeadTemperature
}

/// so_approvals.kind
enum ApprovalKind: String {
    case agent = "agent_application", role = "role_change", payout = "commission_payout", refund, quote = "quotation", other
    var titleKey: String {
        switch self {
        case .agent: "approval.agent"
        case .role: "approval.role"
        case .payout: "approval.payout"
        case .refund: "approval.refund"
        case .quote: "approval.quote"
        case .other: "approval.other"
        }
    }
    var symbol: String {
        switch self {
        case .agent: "person.badge.plus"
        case .role: "person.2"
        case .payout: "banknote"
        case .refund: "arrow.uturn.backward.circle"
        case .quote: "doc.text"
        case .other: "square.grid.2x2"
        }
    }
}

struct Approval: Identifiable, Hashable {
    let id: String
    var kind: ApprovalKind
    var subject: String
}

enum ActivityKind: String {
    case order, request, agent, payment
    var titleKey: String { "activity.\(rawValue)" }
    var symbol: String {
        switch self {
        case .order: "bag"
        case .request: "square.and.pencil"
        case .agent: "person.crop.circle.badge.plus"
        case .payment: "creditcard"
        }
    }
}

struct Activity: Identifiable, Hashable {
    let id: String
    var kind: ActivityKind
    var argument: String
    var date: Date
}

struct RevenuePoint: Identifiable {
    let month: Date
    let amount: Double
    var id: Date { month }
}

// MARK: - Appearance

enum AppearanceMode: String, CaseIterable, Identifiable {
    case system, light, dark
    var id: String { rawValue }

    static let storageKey = "stellar.appearance"

    var titleKey: String {
        switch self {
        case .system: "me.appearance.system"
        case .light: "me.appearance.light"
        case .dark: "me.appearance.dark"
        }
    }

    var symbol: String {
        switch self {
        case .system: "circle.lefthalf.filled"
        case .light: "sun.max"
        case .dark: "moon"
        }
    }
}

// MARK: - Home ad banners

enum AdTarget: Hashable {
    case product(String)
    case tab(AppTab)
    case link(URL)
}

/// A row of so_banners (active only).
struct AdBanner: Identifiable, Hashable {
    let id: String
    var titles: Localized
    var imageURL: URL?
    var target: AdTarget?
    var title: String { titles.current }

    /// Shown in the Home ad slot until marketing adds rows to so_banners.
    static var defaults: [AdBanner] {
        [
            AdBanner(id: "default-custom", titles: .same(L("home.ad_custom")), imageURL: nil, target: .tab(.custom)),
            AdBanner(id: "default-shop", titles: .same(L("home.ad_shop")), imageURL: nil, target: .tab(.shop)),
        ]
    }
}

// MARK: - Account

enum MembershipTier: String {
    case gold, platinum, partner
    var titleKey: String { "member.\(rawValue)" }
}

extension Role {
    var membership: MembershipTier {
        switch self {
        case .customer: .gold
        case .agent: .partner
        case .admin: .platinum
        }
    }
}

struct UserProfile: Codable, Equatable {
    var name: String
    var email: String
    var phone: String
}

// MARK: - Orders, invoices, commissions

/// so_orders.status
enum OrderStatus: String {
    case pendingPayment = "pending_payment", paid, partiallyPaid = "partially_paid", failed, cancelled, refunded
    var titleKey: String { "order.status.\(rawValue)" }
}

struct OrderItem: Hashable {
    let sku: String
    let names: Localized
    let quantity: Int
    let unitPriceSen: Int
}

struct Order: Identifiable, Hashable {
    let id: String
    let orderNo: String
    let status: OrderStatus
    let paymentStage: String
    let contractTotalSen: Int
    let amountDueSen: Int
    let amountPaidSen: Int
    let createdAt: Date
    let items: [OrderItem]
}

struct Invoice: Identifiable, Hashable {
    let id: String
    let invoiceNo: String
    let orderId: String
    let totalPaidSen: Int
    let paymentStage: String
    let status: String
    let issuerName: String
    let issuerRegNo: String
    let issuedAt: Date
    var issuerEmail: String = AppConfig.supportEmail
    var subtotalExclTaxSen: Int = 0
    var taxRate: Double = 0
    var taxAmountSen: Int = 0
    var isTaxInclusive: Bool = true
}

/// so_commissions.status
enum CommissionStatus: String {
    case pending, available, approved, paid, reversed
    var titleKey: String { "wallet.\(rawValue)" }
}

struct Commission: Identifiable, Hashable {
    let id: String
    let sourceId: String
    let sku: String?
    let commissionSen: Int
    let status: CommissionStatus
    let earnedAt: Date
    let coolingOffUntil: Date
}

/// so_agent_commission_balances (one row per agent).
struct CommissionBalance: Hashable {
    var pendingSen = 0
    var availableSen = 0
    var approvedSen = 0
    var paidSen = 0
    var thresholdSen = 10_000
    var canRequestPayout = false
}

// MARK: - Notifications

/// so_notifications: only i18n keys + params are stored; text is resolved on display.
struct AppNotification: Identifiable, Hashable {
    let id: String
    var symbol: String
    var titleKey: String
    var bodyKey: String?
    /// Positional arguments for the body: order number, formatted amount.
    var args: [String]
    var date: Date
    var isRead = false

    var title: String { L(titleKey) }
    var body: String? { bodyKey.map { key in String(format: L(key), locale: .current, arguments: args.map { $0 as CVarArg }) } }
}
