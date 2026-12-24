import SwiftUI
import Observation
import UIKit

/// App state backed by Supabase (Auth + so_* tables). Signed out = `role` is nil.
/// The role comes from so_profiles.role (server-controlled), never from the client.
@MainActor
@Observable
final class AppState {
    let api = SupabaseAPI()
    @ObservationIgnored private lazy var backend = Backend(api: api)

    /// nil = signed out.
    private(set) var role: Role?
    /// True while restoring a saved session at launch.
    private(set) var restoring: Bool
    private(set) var loading = false
    /// Set when the last refresh failed (shown as a retry banner).
    private(set) var loadFailed = false
    var selectedTab: AppTab = .home

    var products: [Product] = []
    var banners: [AdBanner] = []
    var projects: [Project] = []
    var requests: [CustomRequest] = []
    var approvals: [Approval] = []
    var orders: [Order] = []
    var invoices: [Invoice] = []
    var commissions: [Commission] = []
    var leads: [Lead] = []
    var favorites: Set<String> = []
    var cart: [String: Int] = [:]
    var commissionBalance = CommissionBalance()
    var referralCode: String?
    /// Agent: ids of assigned customers, and their names (readable by the agent under RLS).
    var agentCustomers: [String] = []
    var customerNames: [String: String] = [:]
    var agentCount = 0

    var notificationsEnabled = UserDefaults.standard.object(forKey: "stellar.notifications") as? Bool ?? true {
        didSet { UserDefaults.standard.set(notificationsEnabled, forKey: "stellar.notifications") }
    }
    var profile = UserProfile(name: "", email: "", phone: "")
    var avatar: UIImage?
    var notifications: [AppNotification] = []
    /// Custom page price list (public, so_custom_features) and the customer's current pick: code → quantity.
    var featureGroups: [FeatureGroup] = []
    var features: [CustomFeature] = []
    var featureSelection: [String: Int] = [:]

    init() {
        restoring = api.session != nil
        api.onSignedOut = { [weak self] in self?.resetState() }
        if api.session != nil {
            Task { await restore() }
        }
    }

    var currentRole: Role { role ?? .customer }
    var userId: String? { api.session?.userId }
    var firstName: String {
        let first = String(profile.name.split(separator: " ").first ?? "")
        return first.isEmpty ? String(profile.email.split(separator: "@").first ?? "") : first
    }

    // MARK: Session

    enum AuthResult: Equatable { case signedIn, confirmEmail, failed(String?) }

    private func restore() async {
        defer { restoring = false }
        do {
            try await loadAccount()
        } catch SupabaseAPI.Failure.signedOut {
            resetState()
        } catch {
            // Offline at launch: keep the session, show the retry banner.
            if role == nil { role = .customer }
            loadFailed = true
        }
    }

    func signIn(email: String, password: String) async -> AuthResult {
        await authCall {
            try await self.api.signIn(email: email.trimmingCharacters(in: .whitespaces), password: password)
            try await self.loadAccount()
            return .signedIn
        }
    }

    func signUp(name: String, email: String, password: String) async -> AuthResult {
        await authCall {
            let session = try await self.api.signUp(email: email.trimmingCharacters(in: .whitespaces), password: password,
                                                   fullName: name.trimmingCharacters(in: .whitespaces), locale: currentLanguage())
            guard session != nil else { return .confirmEmail }
            try await self.loadAccount()
            return .signedIn
        }
    }

    func recoverPassword(email: String) async -> Bool {
        (try? await api.recoverPassword(email: email.trimmingCharacters(in: .whitespaces))) != nil
    }

    private func authCall(_ body: () async throws -> AuthResult) async -> AuthResult {
        do {
            return try await body()
        } catch let failure as SupabaseAPI.Failure {
            return .failed(failure.code)
        } catch {
            return .failed(nil)
        }
    }

    func signOut() {
        Task {
            await api.signOut()
            resetState()
        }
    }

    private func resetState() {
        role = nil
        selectedTab = .home
        products = []; banners = []; projects = []; requests = []; approvals = []
        orders = []; invoices = []; commissions = []; leads = []; favorites = []; cart = [:]
        notifications = []; agentCustomers = []
        commissionBalance = CommissionBalance()
        referralCode = nil
        customerNames = [:]
        profile = UserProfile(name: "", email: "", phone: "")
        avatar = nil
        featureSelection = [:]
        loadFailed = false
    }

    private func loadAccount() async throws {
        guard let session = api.session else { throw SupabaseAPI.Failure.signedOut }
        let me = try await backend.me(userId: session.userId)
        profile = UserProfile(name: me?.name ?? "", email: session.email, phone: me?.phone ?? "")
        avatar = (try? Data(contentsOf: avatarURL(session.userId))).flatMap(UIImage.init(data:))
        role = me?.role ?? .customer
        await refreshNow()
    }

    /// Reloads everything the current role can see.
    func refresh() {
        Task { await refreshNow() }
    }

    func refreshNow() async {
        guard let uid = userId else { return }
        let r = currentRole
        loading = true
        var failed = false
        func load<T>(_ work: () async throws -> T) async -> T? {
            do { return try await work() } catch { failed = true; return nil }
        }

        if let list = await load({ try await backend.products(includeInactive: r == .admin) }) {
            var rates: [String: Double] = [:]
            if r != .customer { rates = await load({ try await backend.commissionRates() }) ?? [:] }
            products = list.map { product in
                var p = product
                p.commissionRate = rates[p.id]
                return p
            }
        }
        if let value = await load({ try await backend.banners() }) { banners = value }
        if let value = await load({ try await backend.projects() }) { projects = value }
        if let value = await load({ try await backend.requests() }) { requests = value }
        if let value = await load({ try await backend.featureGroups() }) { featureGroups = value }
        if let value = await load({ try await backend.features() }) { features = value }
        if let value = await load({ try await backend.notifications() }) { notifications = value }
        if let value = await load({ try await backend.orders() }) { orders = value }

        switch r {
        case .customer:
            if let value = await load({ try await backend.cart() }) { cart = value }
            if let value = await load({ try await backend.favorites() }) { favorites = value }
            if let value = await load({ try await backend.invoices() }) { invoices = value }
        case .agent:
            if let value = await load({ try await backend.commissions() }) { commissions = value }
            if let value = await load({ try await backend.commissionBalance(userId: uid) }) { commissionBalance = value }
            if let value = await load({ try await backend.referralCode(userId: uid) }) { referralCode = value }
            if let value = await load({ try await backend.agentCustomerIds(userId: uid) }) { agentCustomers = value }
            let ids = agentCustomers
            if let value = await load({ try await backend.profileNames(ids) }) { customerNames = value }
            if let value = await load({ try await backend.leads() }) { leads = value }
            attachCommissions()
        case .admin:
            if let value = await load({ try await backend.approvals() }) { approvals = value }
            if let value = await load({ try await backend.agentCount() }) { agentCount = value }
            if let value = await load({ try await backend.invoices() }) { invoices = value }
        }
        loading = false
        loadFailed = failed
    }

    /// Agent project cards show the commission recorded for the project's order.
    private func attachCommissions() {
        let byOrder = Dictionary(grouping: commissions.filter { $0.status != .reversed }, by: \.sourceId)
        projects = projects.map { project in
            guard let orderId = project.orderId, let list = byOrder[orderId], !list.isEmpty else { return project }
            var p = project
            p.commission = Double(list.reduce(0) { $0 + $1.commissionSen }) / 100
            p.commissionPaid = list.allSatisfy { $0.status == .paid }
            return p
        }
    }

    // MARK: Account

    private func avatarURL(_ uid: String) -> URL {
        URL.documentsDirectory.appending(path: "avatar-\(uid).jpg")
    }

    enum ProfileResult { case saved, emailConfirmationSent, failed }

    func saveProfile(_ newValue: UserProfile) async -> ProfileResult {
        guard let uid = userId else { return .failed }
        do {
            try await backend.updateProfile(userId: uid, name: newValue.name, phone: newValue.phone)
            var result = ProfileResult.saved
            if !newValue.email.isEmpty, newValue.email.lowercased() != profile.email.lowercased() {
                // Supabase sends a confirmation link; the address changes once it is confirmed.
                try await api.updateUser(["email": newValue.email])
                result = .emailConfirmationSent
            }
            profile = UserProfile(name: newValue.name, email: profile.email, phone: newValue.phone)
            return result
        } catch {
            return .failed
        }
    }

    /// Stored privately on the device.
    func setAvatar(_ image: UIImage) {
        guard let uid = userId else { return }
        avatar = image
        if let data = image.jpegData(compressionQuality: 0.85) {
            try? data.write(to: avatarURL(uid), options: .atomic)
        }
    }

    enum PasswordError: Error { case tooShort, mismatch, wrongCurrent, failed }

    /// Verifies the current password, then updates it through Supabase Auth. nil = success.
    func changePassword(current: String, new: String, confirm: String) async -> PasswordError? {
        guard new.count >= 8 else { return .tooShort }
        guard new == confirm else { return .mismatch }
        do {
            guard try await api.verifyPassword(email: profile.email, password: current) else { return .wrongCurrent }
            try await api.updateUser(["password": new])
            return nil
        } catch {
            return .failed
        }
    }

    func deleteAccount() async -> Backend.DeleteResult {
        let result = await backend.deleteAccount()
        if result == .deleted {
            if let uid = userId { try? FileManager.default.removeItem(at: avatarURL(uid)) }
            api.clearSession()
            resetState()
        }
        return result
    }

    // MARK: Notifications

    var unreadCount: Int { notifications.filter { !$0.isRead }.count }

    func markRead(_ notification: AppNotification) {
        guard let i = notifications.firstIndex(where: { $0.id == notification.id }), !notifications[i].isRead else { return }
        notifications[i].isRead = true
        Task { try? await backend.markRead([notification.id]) }
    }

    func markAllRead() {
        let ids = notifications.filter { !$0.isRead }.map(\.id)
        for i in notifications.indices { notifications[i].isRead = true }
        Task { try? await backend.markRead(ids) }
    }

    // MARK: Role-scoped data (rows are already filtered by RLS)

    var visibleProjects: [Project] { projects }
    var visibleRequests: [CustomRequest] { requests }

    /// Admin KPIs from orders (amount actually received).
    var paidOrders: [Order] { orders.filter { $0.amountPaidSen > 0 } }

    func revenueByMonth(_ months: Int = 6) -> [RevenuePoint] {
        let calendar = Calendar.current
        let thisMonth = calendar.date(from: calendar.dateComponents([.year, .month], from: .now)) ?? .now
        return (0..<months).reversed().map { back in
            let start = calendar.date(byAdding: .month, value: -back, to: thisMonth) ?? thisMonth
            let end = calendar.date(byAdding: .month, value: 1, to: start) ?? start
            let total = paidOrders.filter { $0.createdAt >= start && $0.createdAt < end }.reduce(0) { $0 + $1.amountPaidSen }
            return RevenuePoint(month: start, amount: Double(total) / 100)
        }
    }

    var commissionThisMonth: Double {
        let calendar = Calendar.current
        let total = commissions
            .filter { $0.status != .reversed && calendar.isDate($0.earnedAt, equalTo: .now, toGranularity: .month) }
            .reduce(0) { $0 + $1.commissionSen }
        return Double(total) / 100
    }

    var leadConversion: Double {
        leads.isEmpty ? 0 : Double(leads.filter { $0.temperature == .converted }.count) / Double(leads.count)
    }

    /// Admin feed: latest orders and requests.
    var activities: [Activity] {
        let fromOrders = orders.prefix(10).map {
            Activity(id: $0.id, kind: $0.amountPaidSen > 0 ? .payment : .order, argument: $0.orderNo, date: $0.createdAt)
        }
        let fromRequests = requests.prefix(10).map { Activity(id: $0.id, kind: .request, argument: $0.title, date: $0.date) }
        return Array((fromOrders + fromRequests).sorted { $0.date > $1.date }.prefix(6))
    }

    // MARK: Cart (so_cart_items)

    var cartCount: Int { cartLines.reduce(0) { $0 + $1.quantity } }

    var cartLines: [CartLine] {
        products.compactMap { product in
            guard let qty = cart[product.id], qty > 0 else { return nil }
            return CartLine(product: product, quantity: qty)
        }
    }

    var cartTotalSen: Int { cartLines.reduce(0) { $0 + $1.product.priceSen * $1.quantity } }
    /// What checkout charges now: full price, or 50% deposit for RM3,888+ items (the server recomputes it).
    var cartDueNowSen: Int { cartLines.reduce(0) { $0 + $1.product.dueNowSen * $1.quantity } }

    func addToCart(_ product: Product) {
        setQuantity((cart[product.id] ?? 0) + 1, for: product)
    }

    func setQuantity(_ quantity: Int, for product: Product) {
        let q = min(max(quantity, 0), 99)
        cart[product.id] = q > 0 ? q : nil
        guard let uid = userId else { return }
        Task { try? await backend.setCartQuantity(userId: uid, sku: product.id, quantity: q) }
    }

    /// After a successful payment: the order now exists server-side, so empty the cart and reload orders.
    func checkout() {
        cart = [:]
        guard let uid = userId else { return }
        Task {
            try? await backend.clearCart(userId: uid)
            await refreshNow()
        }
    }

    func toggleFavorite(_ product: Product) {
        let favorite = !favorites.contains(product.id)
        if favorite { favorites.insert(product.id) } else { favorites.remove(product.id) }
        guard let uid = userId else { return }
        Task { try? await backend.setFavorite(userId: uid, sku: product.id, favorite: favorite) }
    }

    // MARK: Admin

    func saveProduct(_ product: Product, isNew: Bool) async -> Bool {
        do {
            try await backend.saveProduct(product, isNew: isNew)
            await refreshNow()
            return true
        } catch {
            return false
        }
    }

    func resolve(_ approval: Approval, approve: Bool) {
        guard let uid = userId else { return }
        approvals.removeAll { $0.id == approval.id }
        Task {
            do { try await backend.decideApproval(id: approval.id, userId: uid, approve: approve) } catch { await refreshNow() }
        }
    }

    func setStatus(_ status: RequestStatus, for request: CustomRequest) {
        if let index = requests.firstIndex(where: { $0.id == request.id }) { requests[index].status = status }
        Task {
            do { try await backend.setRequestStatus(id: request.id, status: status) } catch { await refreshNow() }
        }
    }

    // MARK: Custom requests

    // MARK: Feature picker

    func toggleFeature(_ code: String) {
        if featureSelection.removeValue(forKey: code) == nil { featureSelection[code] = 1 }
    }

    func setFeatureQuantity(_ code: String, _ qty: Int) {
        guard featureSelection[code] != nil else { return }
        featureSelection[code] = min(max(qty, 1), 999)
    }

    /// Selected features in price-list order.
    var selectedFeatures: [CustomFeature] { features.filter { featureSelection[$0.code] != nil } }

    var featureEstimate: FeatureEstimate { FeatureEstimate(features: features, selection: featureSelection) }

    /// `customerId` is required for agents (one of `agentCustomers`). Returns false when the server rejects it.
    func submitRequest(timeline: Timeline?, budgetMin: Int? = nil, budgetMax: Int? = nil,
                       details: String, customerId: String?) async -> Bool {
        guard let uid = userId else { return false }
        let picked = selectedFeatures
        let title: String
        if let first = picked.first {
            title = picked.count == 1 ? first.name.current : "\(first.name.current) +\(picked.count - 1)"
        } else {
            let firstLine = details.split(whereSeparator: \.isNewline).first.map(String.init) ?? details
            title = String(firstLine.prefix(80))
        }
        let items = picked.map { (code: $0.code, qty: featureSelection[$0.code] ?? 1) }
        do {
            try await backend.submitRequest(userId: uid, role: currentRole, customerId: customerId,
                                            title: title.isEmpty ? "—" : title, type: picked.first?.serviceType ?? .system,
                                            items: items, timeline: timeline, budgetMin: budgetMin, budgetMax: budgetMax, details: details)
            featureSelection = [:]
            if let value = try? await backend.requests() { requests = value }
            return true
        } catch {
            return false
        }
    }
}

/// Fallback label for an assigned customer whose profile has no name yet.
func customerLabel(_ id: String) -> String { "#" + id.prefix(8).uppercased() }
