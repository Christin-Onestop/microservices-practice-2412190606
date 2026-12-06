package com.zjgsu.tyt.user.event;

import com.zjgsu.tyt.user.config.RabbitMQConfig;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.amqp.rabbit.annotation.RabbitListener;
import org.springframework.stereotype.Component;

@Component
public class TaskPublishedListener {

    private static final Logger log =
            LoggerFactory.getLogger(TaskPublishedListener.class);

    @RabbitListener(queues = RabbitMQConfig.TASK_QUEUE)
    public void handleTaskPublished(TaskPublishedEvent event) {
        log.info(
                "收到任务发布通知：eventId={}, taskId={}, publisherId={}, title={}, reward={}",
                event.eventId(),
                event.taskId(),
                event.publisherId(),
                event.title(),
                event.reward()
        );
    }
}
