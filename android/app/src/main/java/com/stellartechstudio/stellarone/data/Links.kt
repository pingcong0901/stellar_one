package com.stellartechstudio.stellarone.data

/** Official Stellar Tech Studio pages and contact details shown in the app. */
object Links {
    const val WEBSITE = "https://www.stellartechstudio.com"
    const val PRIVACY = "https://www.stellartechstudio.com/legal/privacy"
    const val TERMS = "https://www.stellartechstudio.com/legal/terms"
    const val ACCOUNT_DELETION = "https://www.stellartechstudio.com/account-deletion"
    const val SUPPORT_EMAIL = "support@stellartechstudio.com"
    const val COMPANY = "STELLAR TECH STUDIO"
    const val SSM = "202603215560"

    /** Catalog link agents share with customers. */
    const val CATALOG = WEBSITE
    fun referral(code: String) = "$WEBSITE/?ref=$code"
}
