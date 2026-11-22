package com.zjgsu.tyt.user.dto;

public record LoginRequest(
        String username,
        String password
) {
}