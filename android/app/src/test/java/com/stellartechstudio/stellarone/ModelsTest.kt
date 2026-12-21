package com.stellartechstudio.stellarone

import com.stellartechstudio.stellarone.data.Localized
import com.stellartechstudio.stellarone.data.OrderStatus
import com.stellartechstudio.stellarone.data.Product
import com.stellartechstudio.stellarone.data.ProductCategory
import com.stellartechstudio.stellarone.data.Role
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class ModelsTest {
    private fun product(sen: Long, ratio: Double) = Product("x", Localized.same("x"), ProductCategory.WEBSITE, sen, depositRatio = ratio)

    @Test fun fullPaymentDueIsPrice() {
        val p = product(288_800, 1.0)
        assertFalse(p.isDeposit)
        assertEquals(288_800L, p.dueNowSen)
    }

    @Test fun depositDueIsHalf() {
        val p = product(388_800, 0.5)
        assertTrue(p.isDeposit)
        assertEquals(194_400L, p.dueNowSen)
    }

    @Test fun roleFallsBackToCustomer() {
        assertEquals(Role.ADMIN, Role.from("admin"))
        assertEquals(Role.AGENT, Role.from("agent"))
        assertEquals(Role.CUSTOMER, Role.from("customer"))
        assertEquals(Role.CUSTOMER, Role.from(null))
        assertEquals(Role.CUSTOMER, Role.from("superuser"))
    }

    @Test fun categoryAndStatusCodesMatchDatabase() {
        assertEquals(listOf("website", "system", "ai", "service"), ProductCategory.entries.map { it.code })
        assertEquals(OrderStatus.PARTIALLY_PAID, OrderStatus.from("partially_paid"))
        assertEquals(OrderStatus.PENDING_PAYMENT, OrderStatus.from("unknown"))
    }
}
