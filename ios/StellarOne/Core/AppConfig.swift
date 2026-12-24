import Foundation

enum AppConfig {
    /// Official site; agents share it as the catalog link.
    static let catalogURL = URL(string: "https://www.stellartechstudio.com")!
    static let referralBase = "https://www.stellartechstudio.com/?ref="

    // Legal pages and support (App Store 5.1.1 / account deletion).
    static let privacyURL = URL(string: "https://www.stellartechstudio.com/legal/privacy")!
    static let termsURL = URL(string: "https://www.stellartechstudio.com/legal/terms")!
    static let accountDeletionURL = URL(string: "https://www.stellartechstudio.com/account-deletion")!
    static let supportEmail = "support@stellartechstudio.com"
    static let supportMailURL = URL(string: "mailto:support@stellartechstudio.com")!
    /// Customer service on WhatsApp, with "Stellar One" pre-filled.
    static let whatsappURL = URL(string: "https://wa.me/601167936058?text=Stellar%20One")!
    static let companyName = "STELLAR TECH STUDIO"
    static let companySSM = "202603215560"
    // Printed on receipts when filled in (leave empty to hide the line).
    static let companyTIN = ""
    static let companyAddress = ""
    /// SST registration number; empty prints "Not registered for SST".
    static let companySST = ""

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
