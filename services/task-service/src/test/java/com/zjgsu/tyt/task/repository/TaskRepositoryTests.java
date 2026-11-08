package com.zjgsu.tyt.task.repository;

import com.zjgsu.tyt.task.entity.Task;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.data.jpa.test.autoconfigure.DataJpaTest;

import java.math.BigDecimal;

import static org.junit.jupiter.api.Assertions.*;

@DataJpaTest(properties = {
        "spring.cloud.nacos.discovery.enabled=false"
})
class TaskRepositoryTests {

    @Autowired
    private TaskRepository taskRepository;

    @Test
    void shouldSaveAndFindTask() {
        Task task = new Task(
                "H2测试任务",
                "测试任务数据持久化",
                new BigDecimal("8.00"),
                1L
        );

        Task savedTask = taskRepository.save(task);

        assertNotNull(savedTask.getId());

        Task foundTask = taskRepository.findById(savedTask.getId())
                .orElseThrow();

        assertEquals("H2测试任务", foundTask.getTitle());
        assertEquals(new BigDecimal("8.00"), foundTask.getReward());
        assertEquals(1L, foundTask.getPublisherId());
        assertEquals("OPEN", foundTask.getStatus());
    }
}