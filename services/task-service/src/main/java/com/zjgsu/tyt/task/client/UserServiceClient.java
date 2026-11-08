package com.zjgsu.tyt.task.client;

import org.springframework.cloud.client.ServiceInstance;
import org.springframework.cloud.client.discovery.DiscoveryClient;
import org.springframework.http.HttpStatus;
import org.springframework.http.client.SimpleClientHttpRequestFactory;
import org.springframework.stereotype.Component;
import org.springframework.web.client.HttpClientErrorException;
import org.springframework.web.client.ResourceAccessException;
import org.springframework.web.client.RestTemplate;
import org.springframework.web.server.ResponseStatusException;

import java.net.URI;
import java.util.List;

@Component
public class UserServiceClient {

    private final RestTemplate restTemplate;
    private final DiscoveryClient discoveryClient;

    public UserServiceClient(DiscoveryClient discoveryClient) {
        this.discoveryClient = discoveryClient;

        SimpleClientHttpRequestFactory factory =
                new SimpleClientHttpRequestFactory();
        factory.setConnectTimeout(2000);
        factory.setReadTimeout(3000);

        this.restTemplate = new RestTemplate(factory);
    }

    public void validateUser(Long userId) {
        // 每次调用都重新查询 user-service 的实例
        List<ServiceInstance> instances =
                discoveryClient.getInstances("user-service");

        if (instances == null || instances.isEmpty()) {
            throw new ResponseStatusException(
                    HttpStatus.SERVICE_UNAVAILABLE,
                    "用户服务当前没有可用实例"
            );
        }

        // 当前先使用发现到的第一个实例
        URI userServiceUri = instances.get(0).getUri()
                .resolve("/api/users/" + userId);

        try {
            restTemplate.getForEntity(userServiceUri, Object.class);
        } catch (HttpClientErrorException e) {
            if (e.getStatusCode() == HttpStatus.NOT_FOUND) {
                throw new IllegalArgumentException(
                        "用户不存在，ID：" + userId);
            }
            throw new ResponseStatusException(
                    HttpStatus.BAD_GATEWAY,
                    "用户服务返回错误：" + e.getStatusCode(), e);
        } catch (ResourceAccessException e) {
            throw new ResponseStatusException(
                    HttpStatus.SERVICE_UNAVAILABLE,
                    "用户服务暂时不可用，请稍后重试", e);
        }
    }
}
