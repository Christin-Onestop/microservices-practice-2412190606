package com.zjgsu.tyt.task.event;

import com.zjgsu.tyt.task.config.RabbitMQConfig;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.amqp.AmqpException;
import org.springframework.amqp.rabbit.core.RabbitTemplate;
import org.springframework.stereotype.Component;

import java.time.LocalDateTime;
import java.util.UUID;

@Component
public class TaskEventPublisher {

    private static final Logger log =
            LoggerFactory.getLogger(TaskEventPublisher.class);

    private final RabbitTemplate rabbitTemplate;

    public TaskEventPublisher(RabbitTemplate rabbitTemplate) {
        this.rabbitTemplate = rabbitTemplate;
    }

    public void publishTaskCreated(
            Long taskId,
            Long publisherId,
            String title,
            java.math.BigDecimal reward) {

        TaskPublishedEvent event = new TaskPublishedEvent(
                UUID.randomUUID().toString(),
                "TaskPublished",
                LocalDateTime.now(),
                taskId,
                publisherId,
                title,
                reward
        );

        try {
            rabbitTemplate.convertAndSend(
                    RabbitMQConfig.TASK_EXCHANGE,
                    RabbitMQConfig.TASK_ROUTING_KEY,
                    event
            );

            log.info("TaskPublished event sent: eventId={}, taskId={}",
                    event.eventId(), taskId);

        } catch (AmqpException ex) {
            log.error("Failed to publish TaskPublished event: taskId={}",
                    taskId, ex);
        }
    }
}
