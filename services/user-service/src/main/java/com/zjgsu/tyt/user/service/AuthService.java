package com.zjgsu.tyt.user.service;

import com.zjgsu.tyt.user.dto.LoginRequest;
import com.zjgsu.tyt.user.dto.LoginResponse;
import com.zjgsu.tyt.user.entity.User;
import com.zjgsu.tyt.user.repository.UserRepository;
import com.zjgsu.tyt.user.security.JwtService;
import org.springframework.http.HttpStatus;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.stereotype.Service;
import org.springframework.web.server.ResponseStatusException;

@Service
public class AuthService {

    private final UserRepository userRepository;
    private final PasswordEncoder passwordEncoder;
    private final JwtService jwtService;

    public AuthService(
            UserRepository userRepository,
            PasswordEncoder passwordEncoder,
            JwtService jwtService
    ) {
        this.userRepository = userRepository;
        this.passwordEncoder = passwordEncoder;
        this.jwtService = jwtService;
    }

    public LoginResponse login(LoginRequest request) {
        if (request == null
                || request.username() == null
                || request.username().isBlank()
                || request.password() == null
                || request.password().isBlank()) {
            throw new ResponseStatusException(
                    HttpStatus.BAD_REQUEST, "用户名和密码不能为空"
            );
        }

        User user = userRepository.findByUsername(request.username())
                .orElseThrow(() -> new ResponseStatusException(
                        HttpStatus.UNAUTHORIZED, "用户名或密码错误"
                ));

        if (user.getPasswordHash() == null
                || !passwordEncoder.matches(
                        request.password(), user.getPasswordHash())) {
            throw new ResponseStatusException(
                    HttpStatus.UNAUTHORIZED, "用户名或密码错误"
            );
        }

        String token = jwtService.generateToken(
                user.getUsername(), user.getRole()
        );

        return new LoginResponse(
                token,
                "Bearer",
                jwtService.getExpiration(),
                user.getUsername(),
                user.getRole()
        );
    }
}