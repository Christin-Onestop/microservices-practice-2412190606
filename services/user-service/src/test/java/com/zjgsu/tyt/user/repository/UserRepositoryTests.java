package com.zjgsu.tyt.user.repository;

import com.zjgsu.tyt.user.entity.User;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.data.jpa.test.autoconfigure.DataJpaTest;

import static org.junit.jupiter.api.Assertions.*;

@DataJpaTest(properties = {
        "spring.cloud.nacos.discovery.enabled=false"
})
class UserRepositoryTests {

    @Autowired
    private UserRepository userRepository;

    @Test
    void shouldSaveAndFindUser() {
        User user = new User("alice-h2", "STUDENT");

        User savedUser = userRepository.save(user);

        assertNotNull(savedUser.getId());

        User foundUser = userRepository.findById(savedUser.getId())
                .orElseThrow();

        assertEquals("alice-h2", foundUser.getUsername());
        assertEquals("STUDENT", foundUser.getRole());
    }
}