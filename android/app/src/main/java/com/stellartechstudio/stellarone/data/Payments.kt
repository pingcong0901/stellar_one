package com.stellartechstudio.stellarone.data

import org.json.JSONArray
import org.json.JSONObject

/**
 * Talks to the `stripe-payment-sheet` Supabase Edge Function with the signed-in user's JWT.
 * Only sku + quantity are sent: the server prices the cart from so_products, creates the
 * pending order and the PaymentIntent. The app never sends amounts.
 */
object Payments {
    data class Session(
        val clientSecret: String,
        val publishableKey: String,
        val orderNo: String?,
        val amountSen: Long,
        val paymentStage: String?,
    )

    sealed class Error : Exception() {
        /** Stripe keys are not set on the server yet. */
        data object NotConfigured : Error()
        data object Network : Error()
        data object SignedOut : Error()
        data class Server(val code: String?) : Error()
    }

    suspend fun createSession(api: SupabaseApi, lines: List<CartLine>): Session {
        val body = JSONObject().put(
            "items",
            JSONArray(lines.map { JSONObject().put("sku", it.product.id).put("quantity", it.quantity) }),
        )
        val (status, json) = try {
            api.invoke("stripe-payment-sheet", body)
        } catch (e: SupabaseApi.Error.Network) {
            throw Error.Network
        } catch (e: SupabaseApi.Error.SignedOut) {
            throw Error.SignedOut
        }
        return when {
            status in 200..299 && json != null && json.has("paymentIntent") -> Session(
                clientSecret = json.getString("paymentIntent"),
                publishableKey = json.getString("publishableKey"),
                orderNo = json.optString("orderNo").ifBlank { null },
                amountSen = json.optLong("amount"),
                paymentStage = json.optString("paymentStage").ifBlank { null },
            )
            status == 401 -> throw Error.SignedOut
            json?.optString("error") == "stripe_not_configured" -> throw Error.NotConfigured
            else -> throw Error.Server(json?.optString("error"))
        }
    }
}
