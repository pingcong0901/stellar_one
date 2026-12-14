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

    /// Demo identity per role until the backend auth is connected.
    var demoName: String {
        switch self {
        case .customer: "Aisha Rahman"
        case .agent: "Daniel Lim"
        case .admin: "Stellar Admin"
        }
    }

    var demoEmail: String {
        switch self {
        case .customer: "aisha@example.com"
        case .agent: "daniel@example.com"
        case .admin: "admin@example.com"
        }
    }
}

enum AppTab: Hashable {
    case home, shop, custom, projects, me
}

// MARK: - Shop

enum ProductCategory: String, CaseIterable, Identifiable {
    case software, hardware, service, template

    var id: String { rawValue }
    var titleKey: String { "shop.cat.\(rawValue)" }

    var symbol: String {
        switch self {
        case .software: "app.badge"
        case .hardware: "desktopcomputer"
        case .service: "wrench.and.screwdriver"
        case .template: "rectangle.3.group"
        }
    }
}

struct Product: Identifiable, Hashable {
    let id: String
    var name: String
    var category: ProductCategory
    var price: Double
    var commissionRate: Double
    var stock: Int
    var symbol: String
    var descriptionKey: String
    var sold: Int = 0
    var listedAt: Date = .now
    /// Editorial ranking used for "Recommended" (lower = higher).
    var rank: Int = 100

    var commission: Double { price * commissionRate }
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
    var client: String
    var agent: String?
    var type: ServiceType
    var budget: String
    var status: RequestStatus
    var date: Date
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
    var client: String
    var agent: String?
    var manager: String
    var value: Double
    var commissionRate: Double
    var stage: ProjectStage
    var progress: Double
    var status: ProjectStatus
    var due: Date
    var commissionPaid: Bool
    var start: Date = .now
    var developer = "Stellar Tech Studio"
    var version = "0.1.0"
    var size = "—"

    var commission: Double { value * commissionRate }
}

// MARK: - Agent & admin

enum LeadTemperature: String {
    case hot, warm, new
    var titleKey: String { self == .new ? "status.new" : "lead.\(rawValue)" }
}

struct Lead: Identifiable, Hashable {
    let id: String
    var name: String
    var company: String
    var temperature: LeadTemperature
    var value: Double
}

enum ApprovalKind: String {
    case agent, refund, quote
    var titleKey: String { "approval.\(rawValue)" }
    var symbol: String {
        switch self {
        case .agent: "person.badge.plus"
        case .refund: "arrow.uturn.backward.circle"
        case .quote: "doc.text"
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
}

struct AdBanner: Identifiable, Hashable {
    let id: String
    var titleKey: String
    var badgeKey: String
    var symbol: String
    /// Gradient stops (hex). Replaced by `imageURL` once ads come from the backend.
    var colors: [UInt32]
    var imageURL: URL? = nil
    var target: AdTarget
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

// MARK: - Notifications

struct AppNotification: Identifiable, Hashable {
    let id: String
    var symbol: String
    /// Already-localized text (built from catalog keys when created).
    var text: String
    var date: Date
    var isRead = false
}
