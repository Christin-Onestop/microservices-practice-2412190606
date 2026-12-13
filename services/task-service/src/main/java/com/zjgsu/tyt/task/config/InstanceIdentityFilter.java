package com.zjgsu.tyt.task.config;

import jakarta.servlet.FilterChain;
import jakarta.servlet.ServletException;
import jakarta.servlet.http.HttpServletRequest;
import jakarta.servlet.http.HttpServletResponse;
import org.springframework.stereotype.Component;
import org.springframework.web.filter.OncePerRequestFilter;

import java.io.IOException;
import java.net.InetAddress;

@Component
public class InstanceIdentityFilter extends OncePerRequestFilter {

    @Override
    protected void doFilterInternal(
            HttpServletRequest request,
            HttpServletResponse response,
            FilterChain filterChain
    ) throws ServletException, IOException {

        String instanceId = System.getenv("HOSTNAME");

        try {
            instanceId = InetAddress.getLocalHost().getHostAddress()
                    + "/" + instanceId;
        } catch (Exception ignored) {
            // 无法获取容器 IP 时，使用 HOSTNAME 标识实例。
        }

        response.setHeader("X-Task-Service-Instance", instanceId);
        filterChain.doFilter(request, response);
    }
}
