import Foundation
import StripePaymentSheet

/// Talks to the `stripe-payment-sheet` Supabase Edge Function with the signed-in user's JWT.
/// Only sku + quantity are sent: the server prices the cart from so_products, creates the
/// pending order and the PaymentIntent. The app never sends amounts.
enum Payments {
    struct Session: Decodable {
        let paymentIntent: String
        let publishableKey: String
        let orderNo: String?
        let amount: Int?
        let paymentStage: String?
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

    static func createSession(api: SupabaseAPI, lines: [CartLine]) async throws -> Session {
        let body: [String: Any] = ["items": lines.map { ["sku": $0.product.id, "quantity": $0.quantity] as [String: Any] }]
        let result: (status: Int, data: Data)
        do {
            result = try await api.invoke("stripe-payment-sheet", body: body)
        } catch SupabaseAPI.Failure.network {
            throw Failure.network
        } catch {
            throw Failure.server(nil)
        }
        if (200..<300).contains(result.status), let session = try? JSONDecoder().decode(Session.self, from: result.data) {
            return session
        }
        let code = (try? JSONSerialization.jsonObject(with: result.data) as? [String: Any])?["error"] as? String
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
