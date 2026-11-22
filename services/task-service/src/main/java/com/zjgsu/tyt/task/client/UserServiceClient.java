package com.zjgsu.tyt.task.client;

import feign.FeignException;
import feign.RetryableException;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Component;
import org.springframework.web.server.ResponseStatusException;

@Component
public class UserServiceClient {

    private final UserServiceFeignClient feignClient;

    public UserServiceClient(UserServiceFeignClient feignClient) {
        this.feignClient = feignClient;
    }

    public void validateUser(Long userId) {
        try {
            feignClient.getUserById(userId);
        } catch (FeignException.NotFound e) {
            throw new ResponseStatusException(
                    HttpStatus.NOT_FOUND,
                    "用户不存在，ID：" + userId,
                    e
            );
        } catch (RetryableException e) {
            throw new ResponseStatusException(
                    HttpStatus.SERVICE_UNAVAILABLE,
                    "用户服务暂时不可用或调用超时，请稍后重试", e);
        } catch (FeignException e) {
            if (e.status() == 503) {
                throw new ResponseStatusException(
                        HttpStatus.SERVICE_UNAVAILABLE,
                        "用户服务当前不可用", e);
            }

            throw new ResponseStatusException(
                    HttpStatus.BAD_GATEWAY,
                    "用户服务调用失败，HTTP 状态码：" + e.status(), e);
        }
    }
}
