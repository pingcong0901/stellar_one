import Foundation

enum AppConfig {
    // TODO: replace with the production domain once it is live.
    static let catalogURL = URL(string: "https://example.com/stellar-one/catalog")!
    static let referralBase = "https://example.com/stellar-one/join?ref="

    /// Supabase project (the anon key is public; Stripe secrets stay on the server).
    static let supabaseURL = URL(string: "https://ujmetvuyevkcutzkxhuw.supabase.co")!
    static let supabaseAnonKey = "eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6InVqbWV0dnV5ZXZrY3V0emt4aHV3Iiwicm9sZSI6ImFub24iLCJpYXQiOjE3OTY5ODE5MTgsImV4cCI6MjExMjU1NzkxOH0.eOiR_0pwlulH96zWvVpyBdObOqe_jRyPpE4olLj_mUA"

    static var version: String {
        let info = Bundle.main.infoDictionary
        let short = info?["CFBundleShortVersionString"] as? String ?? "1.0"
        let build = info?["CFBundleVersion"] as? String ?? "1"
        return "\(short) (\(build))"
    }
}
