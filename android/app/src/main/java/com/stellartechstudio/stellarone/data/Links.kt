package com.stellartechstudio.stellarone.data

/** Official Stellar Tech Studio pages and contact details shown in the app. */
object Links {
    const val WEBSITE = "https://www.stellartechstudio.com"
    const val PRIVACY = "https://www.stellartechstudio.com/legal/privacy"
    const val TERMS = "https://www.stellartechstudio.com/legal/terms"
    const val ACCOUNT_DELETION = "https://www.stellartechstudio.com/account-deletion"
    const val SUPPORT_EMAIL = "support@stellartechstudio.com"
    /** Customer service on WhatsApp, with "Stellar One" pre-filled. */
    const val WHATSAPP = "https://wa.me/601167936058?text=Stellar%20One"
    const val COMPANY = "STELLAR TECH STUDIO"
    const val SSM = "202603215560"
    // Printed on receipts when filled in (leave empty to hide the line).
    const val TIN = ""
    const val ADDRESS = ""
    /** SST registration number; empty prints "Not registered for SST". */
    const val SST = ""

    /** Catalog link agents share with customers. */
    const val CATALOG = WEBSITE
    fun referral(code: String) = "$WEBSITE/?ref=$code"
}
