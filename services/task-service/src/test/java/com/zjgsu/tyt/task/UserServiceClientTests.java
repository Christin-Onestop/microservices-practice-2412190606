package com.zjgsu.tyt.task;

import com.zjgsu.tyt.task.client.UserServiceClient;
import org.junit.jupiter.api.Test;
import org.springframework.cloud.client.discovery.DiscoveryClient;
import org.springframework.http.HttpStatus;
import org.springframework.web.server.ResponseStatusException;

import java.util.Collections;

import static org.junit.jupiter.api.Assertions.*;
import static org.mockito.Mockito.*;

class UserServiceClientTests {

    @Test
    void shouldReturn503WhenNoUserServiceInstance() {
        DiscoveryClient discoveryClient = mock(DiscoveryClient.class);
        when(discoveryClient.getInstances("user-service"))
                .thenReturn(Collections.emptyList());

        UserServiceClient client = new UserServiceClient(discoveryClient);

        ResponseStatusException exception = assertThrows(
                ResponseStatusException.class,
                () -> client.validateUser(1L)
        );

        assertEquals(
                HttpStatus.SERVICE_UNAVAILABLE,
                exception.getStatusCode()
        );

        verify(discoveryClient).getInstances("user-service");
    }
}
