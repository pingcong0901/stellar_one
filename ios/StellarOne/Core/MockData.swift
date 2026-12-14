import Foundation

/// Demo content used until the Stellar One backend is connected.
enum MockData {
    private static func day(_ offset: Int) -> Date {
        Calendar.current.date(byAdding: .day, value: offset, to: .now) ?? .now
    }

    static let ads: [AdBanner] = [
        AdBanner(id: "ad-pos", titleKey: "ad.pos.title", badgeKey: "ad.pos.badge", symbol: "creditcard.and.123",
                 colors: [0x020B1F, 0x0A2A6B, 0x1547A8], target: .product("pos")),
        AdBanner(id: "ad-custom", titleKey: "ad.custom.title", badgeKey: "ad.custom.badge", symbol: "iphone.gen3",
                 colors: [0x05060F, 0x1B1446, 0x3A2A8C], target: .tab(.custom)),
        AdBanner(id: "ad-care", titleKey: "ad.care.title", badgeKey: "ad.care.badge", symbol: "lifepreserver",
                 colors: [0x02120F, 0x063B3A, 0x0E6B5E], target: .product("care")),
    ]

    static let products: [Product] = [
        Product(id: "pos", name: "Stellar POS", category: .software, price: 2999, commissionRate: 0.15, stock: 999, symbol: "creditcard.and.123", descriptionKey: "product.pos.desc", sold: 1280, listedAt: day(-120), rank: 1),
        Product(id: "crm", name: "Stellar CRM", category: .software, price: 1899, commissionRate: 0.15, stock: 999, symbol: "person.text.rectangle", descriptionKey: "product.crm.desc", sold: 640, listedAt: day(-60), rank: 3),
        Product(id: "kiosk", name: "Smart Kiosk K1", category: .hardware, price: 4599, commissionRate: 0.08, stock: 24, symbol: "display", descriptionKey: "product.kiosk.desc", sold: 210, listedAt: day(-14), rank: 2),
        Product(id: "printer", name: "Receipt Printer P80", category: .hardware, price: 459, commissionRate: 0.08, stock: 120, symbol: "printer", descriptionKey: "product.printer.desc", sold: 1890, listedAt: day(-200), rank: 5),
        Product(id: "template", name: "Aurora Web Template", category: .template, price: 1299, commissionRate: 0.2, stock: 999, symbol: "safari", descriptionKey: "product.template.desc", sold: 430, listedAt: day(-5), rank: 4),
        Product(id: "care", name: "Stellar Care Plan", category: .service, price: 2400, commissionRate: 0.1, stock: 999, symbol: "lifepreserver", descriptionKey: "product.care.desc", sold: 760, listedAt: day(-30), rank: 6),
    ]

    static let projects: [Project] = [
        Project(id: "p1", name: "Kopi Lane Ordering App", client: "Aisha Rahman", agent: "Daniel Lim", manager: "Mei Tan", value: 38000, commissionRate: 0.1, stage: .development, progress: 0.62, status: .inProgress, due: day(62), commissionPaid: false, start: day(-48), version: "0.8.3", size: "46.2 MB"),
        Project(id: "p2", name: "Nova Clinic Website", client: "Aisha Rahman", agent: nil, manager: "Arif Hakim", value: 12500, commissionRate: 0, stage: .testing, progress: 0.9, status: .review, due: day(9), commissionPaid: false, start: day(-75), version: "1.0.0-rc2", size: "—"),
        Project(id: "p3", name: "Harbor Logistics ERP", client: "Harbor Logistics", agent: "Daniel Lim", manager: "Mei Tan", value: 86000, commissionRate: 0.08, stage: .design, progress: 0.28, status: .inProgress, due: day(140), commissionPaid: false, start: day(-20), version: "0.2.0", size: "—"),
        Project(id: "p4", name: "Lumi Beauty Store", client: "Lumi Beauty", agent: "Daniel Lim", manager: "Arif Hakim", value: 18800, commissionRate: 0.1, stage: .launch, progress: 1, status: .completed, due: day(-20), commissionPaid: true, start: day(-140), version: "1.0.0", size: "38.9 MB"),
        Project(id: "p5", name: "Greenfield School Portal", client: "Greenfield School", agent: "Siti Nur", manager: "Mei Tan", value: 24000, commissionRate: 0.1, stage: .discovery, progress: 0.1, status: .inProgress, due: day(95), commissionPaid: false, start: day(-6), version: "0.1.0", size: "—"),
    ]

    static let requests: [CustomRequest] = [
        CustomRequest(id: "r1", title: "Loyalty mini app", client: "Aisha Rahman", agent: nil, type: .app, budget: "RM 20k–50k", status: .quoting, date: day(-2)),
        CustomRequest(id: "r2", title: "Warehouse dashboard", client: "Harbor Logistics", agent: "Daniel Lim", type: .system, budget: "RM 50k+", status: .new, date: day(-1)),
        CustomRequest(id: "r3", title: "Brand refresh & UI kit", client: "Lumi Beauty", agent: "Daniel Lim", type: .design, budget: "RM 5k–20k", status: .approved, date: day(-9)),
        CustomRequest(id: "r4", title: "Company profile site", client: "Vista Properties", agent: "Siti Nur", type: .web, budget: "< RM 5k", status: .rejected, date: day(-15)),
    ]

    static let leads: [Lead] = [
        Lead(id: "l1", name: "Jason Wong", company: "Wong Trading", temperature: .hot, value: 42000),
        Lead(id: "l2", name: "Nurul Izzah", company: "Izzah Bakery", temperature: .warm, value: 8500),
        Lead(id: "l3", name: "Ravi Kumar", company: "RK Fitness", temperature: .new, value: 15000),
    ]

    static let approvals: [Approval] = [
        Approval(id: "a1", kind: .agent, subject: "Siti Nur"),
        Approval(id: "a2", kind: .quote, subject: "Harbor Logistics · RM 86,000"),
        Approval(id: "a3", kind: .refund, subject: "#1019 · RM 459"),
    ]

    static let activities: [Activity] = [
        Activity(id: "e1", kind: .order, argument: "#1024", date: .now.addingTimeInterval(-60 * 12)),
        Activity(id: "e2", kind: .request, argument: "Harbor Logistics", date: .now.addingTimeInterval(-60 * 60 * 3)),
        Activity(id: "e3", kind: .payment, argument: "RM 12,500", date: .now.addingTimeInterval(-60 * 60 * 20)),
        Activity(id: "e4", kind: .agent, argument: "Siti Nur", date: .now.addingTimeInterval(-60 * 60 * 30)),
    ]

    static func notifications(for role: Role) -> [AppNotification] {
        let ago: (Double) -> Date = { Date.now.addingTimeInterval(-$0 * 60) }
        switch role {
        case .customer:
            return [
                AppNotification(id: "n1", symbol: "square.stack.3d.up", text: L("notif.project_stage", "Kopi Lane Ordering App", L("projects.ms.development")), date: ago(25)),
                AppNotification(id: "n2", symbol: "doc.text", text: L("notif.quote_ready", "Loyalty mini app"), date: ago(180)),
                AppNotification(id: "n3", symbol: "shippingbox", text: L("notif.order_shipped", "#1021"), date: ago(60 * 26), isRead: true),
            ]
        case .agent:
            return [
                AppNotification(id: "n1", symbol: "banknote", text: L("notif.commission_paid", "RM 1,880"), date: ago(40)),
                AppNotification(id: "n2", symbol: "person.badge.plus", text: L("notif.new_lead", "Jason Wong"), date: ago(240)),
                AppNotification(id: "n3", symbol: "square.stack.3d.up", text: L("notif.project_stage", "Harbor Logistics ERP", L("projects.ms.design")), date: ago(60 * 30), isRead: true),
            ]
        case .admin:
            return activities.map {
                AppNotification(id: $0.id, symbol: $0.kind.symbol, text: L($0.kind.titleKey, $0.argument), date: $0.date, isRead: $0.id == "e4")
            }
        }
    }

    static let revenue: [RevenuePoint] = {
        let amounts: [Double] = [98, 122, 115, 148, 162, 186]
        return amounts.enumerated().map { index, value in
            let month = Calendar.current.date(byAdding: .month, value: index - 5, to: .now) ?? .now
            return RevenuePoint(month: month, amount: value * 1000)
        }
    }()
}
