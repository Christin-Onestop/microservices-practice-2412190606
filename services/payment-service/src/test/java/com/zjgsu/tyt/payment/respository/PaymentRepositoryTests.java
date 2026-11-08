package com.zjgsu.tyt.payment.repository;

import com.zjgsu.tyt.payment.entity.Payment;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.data.jpa.test.autoconfigure.DataJpaTest;

import java.math.BigDecimal;

import static org.junit.jupiter.api.Assertions.*;

@DataJpaTest(properties = {
        "spring.cloud.nacos.discovery.enabled=false"
})
class PaymentRepositoryTests {

    @Autowired
    private PaymentRepository paymentRepository;

    @Test
    void shouldSaveAndFindPayment() {
        Payment payment = new Payment(
                1L,
                1L,
                2L,
                new BigDecimal("8.00")
        );

        Payment savedPayment = paymentRepository.save(payment);

        assertNotNull(savedPayment.getId());

        Payment foundPayment = paymentRepository.findById(savedPayment.getId())
                .orElseThrow();

        assertEquals(1L, foundPayment.getTaskId());
        assertEquals(1L, foundPayment.getPayerId());
        assertEquals(2L, foundPayment.getPayeeId());
        assertEquals(new BigDecimal("8.00"), foundPayment.getAmount());
        assertEquals("PENDING", foundPayment.getStatus());
    }
}