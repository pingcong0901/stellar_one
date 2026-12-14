import Foundation

enum AppConfig {
    // TODO: replace with the production domain once it is live.
    static let catalogURL = URL(string: "https://example.com/stellar-one/catalog")!
    static let referralBase = "https://example.com/stellar-one/join?ref="

    static var version: String {
        let info = Bundle.main.infoDictionary
        let short = info?["CFBundleShortVersionString"] as? String ?? "1.0"
        let build = info?["CFBundleVersion"] as? String ?? "1"
        return "\(short) (\(build))"
    }
}
