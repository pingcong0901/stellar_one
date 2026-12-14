import Foundation
import StripePaymentSheet

/// Talks to the `stripe-payment-sheet` Supabase Edge Function, which creates the
/// PaymentIntent with the secret key and prices the cart on the server.
enum Payments {
    struct Session: Decodable {
        let paymentIntent: String
        let publishableKey: String
    }

    enum Failure: Error {
        /// Stripe keys are not set on the server yet.
        case notConfigured
        case network
        case server(String?)

        var messageKey: String {
            switch self {
            case .notConfigured: "pay.unavailable"
            case .network: "pay.network"
            case .server: "pay.failed"
            }
        }
    }

    /// Deep link Stripe returns to after bank / wallet redirects (FPX, GrabPay…).
    static let returnURL = "stellarone://stripe-redirect"

    static func createSession(lines: [CartLine], email: String?) async throws -> Session {
        var request = URLRequest(url: AppConfig.supabaseURL.appending(path: "functions/v1/stripe-payment-sheet"))
        request.httpMethod = "POST"
        request.timeoutInterval = 20
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue(AppConfig.supabaseAnonKey, forHTTPHeaderField: "apikey")
        request.setValue("Bearer \(AppConfig.supabaseAnonKey)", forHTTPHeaderField: "Authorization")
        var body: [String: Any] = [
            "items": lines.map { ["id": $0.product.id, "quantity": $0.quantity] },
        ]
        if let email, !email.isEmpty { body["email"] = email }
        request.httpBody = try JSONSerialization.data(withJSONObject: body)

        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await URLSession.shared.data(for: request)
        } catch {
            throw Failure.network
        }
        let status = (response as? HTTPURLResponse)?.statusCode ?? 0
        if (200..<300).contains(status), let session = try? JSONDecoder().decode(Session.self, from: data) {
            return session
        }
        let code = (try? JSONSerialization.jsonObject(with: data) as? [String: Any])?["error"] as? String
        throw code == "stripe_not_configured" ? Failure.notConfigured : Failure.server(code)
    }

    /// Native Stripe payment sheet for the session.
    static func paymentSheet(for session: Session) -> PaymentSheet {
        StripeAPI.defaultPublishableKey = session.publishableKey
        var configuration = PaymentSheet.Configuration()
        configuration.merchantDisplayName = "Stellar One"
        configuration.allowsDelayedPaymentMethods = true
        configuration.returnURL = returnURL
        return PaymentSheet(paymentIntentClientSecret: session.paymentIntent, configuration: configuration)
    }
}
