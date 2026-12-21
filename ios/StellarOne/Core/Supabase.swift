import Foundation
import Security

/// Minimal Supabase client (Auth + PostgREST + Edge Functions) over URLSession.
///
/// Only the public anon key ships in the app; every data request carries the signed-in
/// user's access token, so row-level security decides what each role can read or write.
/// Stripe and Anthropic secrets stay in Supabase Edge Function secrets.
final class SupabaseAPI: @unchecked Sendable {
    struct Session: Codable, Equatable {
        var accessToken: String
        var refreshToken: String
        /// Epoch seconds.
        var expiresAt: TimeInterval
        var userId: String
        var email: String
    }

    enum Failure: Error, Equatable {
        case network
        /// Session missing or expired and could not be refreshed: sign in again.
        case signedOut
        case http(status: Int, code: String?)

        var code: String? {
            switch self {
            case .network: "network"
            case .signedOut: "signed_out"
            case .http(_, let code): code
            }
        }
    }

    private let baseURL: URL
    private let anonKey: String
    private let lock = NSLock()
    private var refreshTask: Task<String, Error>?

    /// Called on the main actor when the stored session becomes unusable.
    var onSignedOut: (@MainActor () -> Void)?

    private(set) var session: Session? {
        get { lock.withLock { _session } }
        set {
            lock.withLock { _session = newValue }
            Keychain.save(newValue)
        }
    }
    private var _session: Session?

    init(baseURL: URL = AppConfig.supabaseURL, anonKey: String = AppConfig.supabaseAnonKey) {
        self.baseURL = baseURL
        self.anonKey = anonKey
        _session = Keychain.load()
    }

    // MARK: Auth

    @discardableResult
    func signIn(email: String, password: String) async throws -> Session {
        let data = try await send("POST", "/auth/v1/token", query: [URLQueryItem(name: "grant_type", value: "password")],
                                  body: ["email": email, "password": password], token: nil)
        return try store(parseAuth(data))
    }

    /// Returns nil when the project requires email confirmation before the first sign-in.
    func signUp(email: String, password: String, fullName: String, locale: String) async throws -> Session? {
        let body: [String: Any] = ["email": email, "password": password, "data": ["full_name": fullName, "locale": locale]]
        let data = try await send("POST", "/auth/v1/signup", body: body, token: nil)
        let json = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any]
        guard json?["access_token"] != nil else { return nil }
        return try store(parseAuth(data))
    }

    func recoverPassword(email: String) async throws {
        _ = try await send("POST", "/auth/v1/recover", body: ["email": email], token: nil)
    }

    /// Re-checks a password without replacing the current session (before changing it).
    func verifyPassword(email: String, password: String) async throws -> Bool {
        do {
            _ = try await send("POST", "/auth/v1/token", query: [URLQueryItem(name: "grant_type", value: "password")],
                               body: ["email": email, "password": password], token: nil)
            return true
        } catch Failure.http(let status, _) where status == 400 {
            return false
        }
    }

    /// PUT /auth/v1/user — change email (sends a confirmation link) or password.
    func updateUser(_ changes: [String: Any]) async throws {
        _ = try await authed("PUT", "/auth/v1/user", body: changes)
    }

    func signOut() async {
        if let token = session?.accessToken {
            _ = try? await send("POST", "/auth/v1/logout", token: token)
        }
        clearSession()
    }

    func clearSession() {
        session = nil
    }

    // MARK: PostgREST

    /// GET /rest/v1/<table>?<query>
    func select(_ table: String, _ query: [String: String]) async throws -> Data {
        try await authed("GET", "/rest/v1/\(table)", query: query.map { URLQueryItem(name: $0.key, value: $0.value) })
    }

    func insert(_ table: String, _ body: Any, upsertOn conflict: String? = nil) async throws {
        var prefer = "return=minimal"
        var query: [URLQueryItem] = []
        if let conflict {
            prefer += ",resolution=merge-duplicates"
            query.append(URLQueryItem(name: "on_conflict", value: conflict))
        }
        _ = try await authed("POST", "/rest/v1/\(table)", query: query, body: body, prefer: prefer)
    }

    /// PATCH rows matching `filter` (PostgREST syntax, e.g. ["id": "eq.<uuid>"]).
    func update(_ table: String, _ filter: [String: String], _ body: [String: Any]) async throws {
        _ = try await authed("PATCH", "/rest/v1/\(table)", query: filter.map { URLQueryItem(name: $0.key, value: $0.value) },
                             body: body, prefer: "return=minimal")
    }

    func delete(_ table: String, _ filter: [String: String]) async throws {
        _ = try await authed("DELETE", "/rest/v1/\(table)", query: filter.map { URLQueryItem(name: $0.key, value: $0.value) },
                             prefer: "return=minimal")
    }

    // MARK: Edge Functions

    /// Calls an Edge Function with the user's JWT. Returns the HTTP status and body (also for 4xx/5xx).
    func invoke(_ name: String, body: [String: Any], timeout: TimeInterval = 30) async throws -> (status: Int, data: Data) {
        do {
            let data = try await authed("POST", "/functions/v1/\(name)", body: body, timeout: timeout)
            return (200, data)
        } catch Failure.http(let status, let code) {
            let payload = (try? JSONSerialization.data(withJSONObject: ["error": code ?? ""])) ?? Data()
            return (status, payload)
        }
    }

    // MARK: Internals

    private func authed(_ method: String, _ path: String, query: [URLQueryItem] = [], body: Any? = nil,
                        prefer: String? = nil, timeout: TimeInterval = 20) async throws -> Data {
        let token = try await validAccessToken()
        do {
            return try await send(method, path, query: query, body: body, token: token, prefer: prefer, timeout: timeout)
        } catch Failure.http(let status, _) where status == 401 {
            // Token revoked or clock skew: refresh once and retry.
            let fresh = try await refresh(force: true)
            return try await send(method, path, query: query, body: body, token: fresh, prefer: prefer, timeout: timeout)
        }
    }

    private func validAccessToken() async throws -> String {
        guard let current = session else { throw Failure.signedOut }
        if current.expiresAt - Date().timeIntervalSince1970 > 60 { return current.accessToken }
        return try await refresh(force: false)
    }

    private func refresh(force: Bool) async throws -> String {
        if let running = lock.withLock({ refreshTask }) { return try await running.value }
        let task = Task<String, Error> { [self] in
            defer { lock.withLock { refreshTask = nil } }
            guard let current = session else { throw Failure.signedOut }
            if !force, current.expiresAt - Date().timeIntervalSince1970 > 60 { return current.accessToken }
            do {
                let data = try await send("POST", "/auth/v1/token", query: [URLQueryItem(name: "grant_type", value: "refresh_token")],
                                          body: ["refresh_token": current.refreshToken], token: nil)
                return try store(parseAuth(data)).accessToken
            } catch Failure.http {
                clearSession()
                if let callback = onSignedOut { await callback() }
                throw Failure.signedOut
            }
        }
        lock.withLock { refreshTask = task }
        return try await task.value
    }

    private func send(_ method: String, _ path: String, query: [URLQueryItem] = [], body: Any? = nil,
                      token: String?, prefer: String? = nil, timeout: TimeInterval = 20) async throws -> Data {
        var components = URLComponents(url: baseURL.appending(path: path), resolvingAgainstBaseURL: false)!
        if !query.isEmpty { components.queryItems = query }
        var request = URLRequest(url: components.url!)
        request.httpMethod = method
        request.timeoutInterval = timeout
        request.setValue(anonKey, forHTTPHeaderField: "apikey")
        request.setValue("Bearer \(token ?? anonKey)", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        if let prefer { request.setValue(prefer, forHTTPHeaderField: "Prefer") }
        if let body {
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
            request.httpBody = try JSONSerialization.data(withJSONObject: body)
        }
        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await URLSession.shared.data(for: request)
        } catch {
            throw Failure.network
        }
        let status = (response as? HTTPURLResponse)?.statusCode ?? 0
        guard (200..<300).contains(status) else {
            let json = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any]
            // Auth uses error_code / error, PostgREST uses code, Edge Functions use error.
            let code = [json?["error_code"], json?["error"], json?["code"]]
                .compactMap { $0 as? String }
                .first { !$0.isEmpty }
            throw Failure.http(status: status, code: code)
        }
        return data
    }

    private func parseAuth(_ data: Data) throws -> Session {
        struct Auth: Decodable {
            struct User: Decodable { let id: String; let email: String? }
            let access_token: String
            let refresh_token: String
            let expires_at: TimeInterval?
            let expires_in: TimeInterval?
            let user: User
        }
        let auth = try JSONDecoder().decode(Auth.self, from: data)
        return Session(
            accessToken: auth.access_token,
            refreshToken: auth.refresh_token,
            expiresAt: auth.expires_at ?? (Date().timeIntervalSince1970 + (auth.expires_in ?? 3600)),
            userId: auth.user.id,
            email: auth.user.email ?? ""
        )
    }

    @discardableResult
    private func store(_ value: Session) throws -> Session {
        session = value
        return value
    }
}

/// Stores the auth session in the Keychain (this device only, after first unlock).
private enum Keychain {
    private static let service = "com.stellartechstudio.stellarone.auth"
    private static let account = "session"

    private static var query: [String: Any] {
        [kSecClass as String: kSecClassGenericPassword,
         kSecAttrService as String: service,
         kSecAttrAccount as String: account]
    }

    static func save(_ session: SupabaseAPI.Session?) {
        SecItemDelete(query as CFDictionary)
        guard let session, let data = try? JSONEncoder().encode(session) else { return }
        var attributes = query
        attributes[kSecValueData as String] = data
        attributes[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        SecItemAdd(attributes as CFDictionary, nil)
    }

    static func load() -> SupabaseAPI.Session? {
        var lookup = query
        lookup[kSecReturnData as String] = true
        lookup[kSecMatchLimit as String] = kSecMatchLimitOne
        var item: CFTypeRef?
        guard SecItemCopyMatching(lookup as CFDictionary, &item) == errSecSuccess, let data = item as? Data else { return nil }
        return try? JSONDecoder().decode(SupabaseAPI.Session.self, from: data)
    }
}
