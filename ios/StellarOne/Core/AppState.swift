import SwiftUI
import Observation

@Observable
final class AppState {
    private static let roleKey = "stellar.role"

    /// nil = signed out.
    var role: Role? {
        didSet { UserDefaults.standard.set(role?.rawValue, forKey: Self.roleKey) }
    }
    var selectedTab: AppTab = .home

    var products = MockData.products
    var projects = MockData.projects
    var requests = MockData.requests
    var approvals = MockData.approvals
    var favorites: Set<String> = []
    var cart: [String: Int] = [:]
    var notificationsEnabled = true

    init() {
        if let raw = UserDefaults.standard.string(forKey: Self.roleKey) {
            role = Role(rawValue: raw)
        }
    }

    var currentRole: Role { role ?? .customer }
    var displayName: String { currentRole.demoName }
    var firstName: String { String(displayName.split(separator: " ").first ?? "") }

    // MARK: Session

    func signIn(as role: Role) {
        selectedTab = .home
        self.role = role
    }

    func signOut() {
        cart = [:]
        role = nil
    }

    // MARK: Role-scoped data

    var visibleProjects: [Project] {
        switch currentRole {
        case .admin: projects
        case .agent: projects.filter { $0.agent == displayName }
        case .customer: projects.filter { $0.client == displayName }
        }
    }

    var visibleRequests: [CustomRequest] {
        switch currentRole {
        case .admin: requests
        case .agent: requests.filter { $0.agent == displayName }
        case .customer: requests.filter { $0.client == displayName }
        }
    }

    // MARK: Cart

    var cartCount: Int { cart.values.reduce(0, +) }

    var cartLines: [CartLine] {
        products.compactMap { product in
            guard let qty = cart[product.id], qty > 0 else { return nil }
            return CartLine(product: product, quantity: qty)
        }
    }

    var cartTotal: Double {
        cartLines.reduce(0) { $0 + $1.product.price * Double($1.quantity) }
    }

    func addToCart(_ product: Product) {
        cart[product.id, default: 0] += 1
    }

    func setQuantity(_ quantity: Int, for product: Product) {
        cart[product.id] = quantity > 0 ? quantity : nil
    }

    func checkout() {
        cart = [:]
    }

    func toggleFavorite(_ product: Product) {
        if favorites.contains(product.id) {
            favorites.remove(product.id)
        } else {
            favorites.insert(product.id)
        }
    }

    // MARK: Admin

    func upsert(_ product: Product) {
        if let index = products.firstIndex(where: { $0.id == product.id }) {
            products[index] = product
        } else {
            products.insert(product, at: 0)
        }
    }

    func resolve(_ approval: Approval) {
        approvals.removeAll { $0.id == approval.id }
    }

    func setStatus(_ status: RequestStatus, for request: CustomRequest) {
        guard let index = requests.firstIndex(where: { $0.id == request.id }) else { return }
        requests[index].status = status
    }

    // MARK: Custom requests

    func submitRequest(type: ServiceType, budget: String, details: String, client: String?) {
        let title = details.split(whereSeparator: \.isNewline).first.map { String($0) } ?? details
        let request = CustomRequest(
            id: UUID().uuidString,
            title: String(title.prefix(40)),
            client: (client?.isEmpty == false ? client : nil) ?? displayName,
            agent: currentRole == .agent ? displayName : nil,
            type: type,
            budget: budget,
            status: .new,
            date: .now
        )
        requests.insert(request, at: 0)
    }
}
