package com.zjgsu.tyt.user.config;

import com.zjgsu.tyt.user.entity.User;
import com.zjgsu.tyt.user.repository.UserRepository;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.boot.CommandLineRunner;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;
import org.springframework.security.crypto.password.PasswordEncoder;

@Configuration
public class DemoUserInitializer {

    @Bean
    public CommandLineRunner initializeDemoUsers(
            UserRepository userRepository,
            PasswordEncoder passwordEncoder,
            @Value("${AUTH_DEMO_STUDENT_PASSWORD}") String studentPassword,
            @Value("${AUTH_DEMO_ADMIN_PASSWORD}") String adminPassword) {

        return args -> {
            createUser(userRepository, passwordEncoder,
                    "student01", "STUDENT", studentPassword);

            createUser(userRepository, passwordEncoder,
                    "admin01", "ADMIN", adminPassword);
        };
    }

    private void createUser(
            UserRepository repository,
            PasswordEncoder encoder,
            String username,
            String role,
            String password) {

        User user = repository.findByUsername(username)
                .orElseGet(() -> new User(username, role));

        user.setRole(role);

        if (user.getPasswordHash() == null) {
            user.setPasswordHash(encoder.encode(password));
        }

        repository.save(user);
    }
}
