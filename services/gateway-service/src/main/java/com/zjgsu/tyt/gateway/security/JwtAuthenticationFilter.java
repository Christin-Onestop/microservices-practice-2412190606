package com.zjgsu.tyt.gateway.security;

import io.jsonwebtoken.Claims;
import org.springframework.core.Ordered;
import org.springframework.core.annotation.Order;
import org.springframework.http.HttpHeaders;
import org.springframework.http.HttpMethod;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Component;
import org.springframework.cloud.gateway.filter.GlobalFilter;
import org.springframework.web.server.ServerWebExchange;
import reactor.core.publisher.Mono;

@Component
@Order(Ordered.HIGHEST_PRECEDENCE)
public class JwtAuthenticationFilter implements GlobalFilter {

    private final JwtService jwtService;

    public JwtAuthenticationFilter(JwtService jwtService) {
        this.jwtService = jwtService;
    }

    @Override
    public Mono<Void> filter(
            ServerWebExchange exchange,
            org.springframework.cloud.gateway.filter.GatewayFilterChain chain
    ) {
        String path = exchange.getRequest().getURI().getPath();

        // 先清理客户端伪造的身份请求头
        ServerWebExchange sanitizedExchange = exchange.mutate()
                .request(builder -> builder.headers(headers -> {
                    headers.remove("X-User-Id");
                    headers.remove("X-Username");
                    headers.remove("X-User-Role");
                    headers.remove("X-Gateway-User");
                    headers.remove("X-Gateway-Role");
                }))
                .build();

        // 登录接口允许匿名访问
        boolean loginRequest =
                HttpMethod.POST.equals(exchange.getRequest().getMethod())
                && "/api/auth/login".equals(path);

        if (loginRequest || !path.startsWith("/api/")) {
            return chain.filter(sanitizedExchange);
        }

        // 读取 Bearer Token
        String authorization = exchange.getRequest()
                .getHeaders()
                .getFirst(HttpHeaders.AUTHORIZATION);

        if (authorization == null || !authorization.startsWith("Bearer ")) {
            return unauthorized(exchange);
        }

        String token = authorization.substring(7);

        try {
            Claims claims = jwtService.parseToken(token);

            String username = claims.getSubject();
            String role = claims.get("role", String.class);

            if (username == null || username.isBlank()
                    || role == null || role.isBlank()) {
                return unauthorized(exchange);
            }

            // 管理员接口必须具有 ADMIN 角色
            if (path.startsWith("/api/admin/")
                    && !"ADMIN".equals(role)) {
                return forbidden(exchange);
            }

            // 使用验证后的身份信息覆盖请求头
            ServerWebExchange authenticatedExchange = sanitizedExchange.mutate()
                    .request(builder -> builder.headers(headers -> {
                        headers.set("X-Username", username);
                        headers.set("X-User-Role", role);
                    }))
                    .build();

            return chain.filter(authenticatedExchange);

        } catch (Exception exception) {
            return unauthorized(exchange);
        }
    }

    private Mono<Void> unauthorized(ServerWebExchange exchange) {
        exchange.getResponse().setStatusCode(HttpStatus.UNAUTHORIZED);
        return exchange.getResponse().setComplete();
    }

    private Mono<Void> forbidden(ServerWebExchange exchange) {
        exchange.getResponse().setStatusCode(HttpStatus.FORBIDDEN);
        return exchange.getResponse().setComplete();
    }
}
