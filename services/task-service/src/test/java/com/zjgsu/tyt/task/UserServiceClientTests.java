package com.zjgsu.tyt.task;

import com.zjgsu.tyt.task.client.UserServiceClient;
import com.zjgsu.tyt.task.client.UserServiceFeignClient;
import feign.FeignException;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.http.HttpStatus;
import org.springframework.web.server.ResponseStatusException;

import java.util.Map;

import static org.junit.jupiter.api.Assertions.*;
import static org.mockito.Mockito.*;

class UserServiceClientTests {

    private UserServiceFeignClient feignClient;
    private UserServiceClient client;

    @BeforeEach
    void setUp() {
        feignClient = mock(UserServiceFeignClient.class);
        client = new UserServiceClient(feignClient);
    }

    @Test
    void shouldValidateUserSuccessfully() {
        when(feignClient.getUserById(1L))
                .thenReturn(Map.of("id", 1L, "username", "alice"));

        assertDoesNotThrow(() -> client.validateUser(1L));

        verify(feignClient).getUserById(1L);
    }

    @Test
    void shouldThrowExceptionWhenUserNotFound() {
        FeignException.NotFound notFound =
                mock(FeignException.NotFound.class);

        when(feignClient.getUserById(999L))
                .thenThrow(notFound);

        IllegalArgumentException exception = assertThrows(
                IllegalArgumentException.class,
                () -> client.validateUser(999L)
        );

        assertTrue(exception.getMessage().contains("用户不存在"));
    }

    @Test
    void shouldReturn503WhenUserServiceUnavailable() {
        FeignException feignException = mock(FeignException.class);
        when(feignException.status()).thenReturn(503);

        when(feignClient.getUserById(1L))
                .thenThrow(feignException);

        ResponseStatusException exception = assertThrows(
                ResponseStatusException.class,
                () -> client.validateUser(1L)
        );

        assertEquals(
                HttpStatus.SERVICE_UNAVAILABLE,
                exception.getStatusCode()
        );
    }
}
