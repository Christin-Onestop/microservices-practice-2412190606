package com.zjgsu.tyt.user.config;

import org.springframework.amqp.core.Binding;
import org.springframework.amqp.core.BindingBuilder;
import org.springframework.amqp.core.Queue;
import org.springframework.amqp.core.TopicExchange;
import org.springframework.amqp.support.converter.JacksonJsonMessageConverter;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;

@Configuration
public class RabbitMQConfig {

    public static final String TASK_EXCHANGE =
            "campusrunner.task.exchange";

    public static final String TASK_QUEUE =
            "campusrunner.user.task-published.queue";

    public static final String TASK_ROUTING_KEY =
            "task.published";

    @Bean
    public TopicExchange taskExchange() {
        return new TopicExchange(TASK_EXCHANGE, true, false);
    }

    @Bean
    public Queue taskPublishedQueue() {
        return new Queue(TASK_QUEUE, true);
    }

    @Bean
    public Binding taskPublishedBinding(
            Queue taskPublishedQueue,
            TopicExchange taskExchange) {
        return BindingBuilder
                .bind(taskPublishedQueue)
                .to(taskExchange)
                .with(TASK_ROUTING_KEY);
    }

    @Bean
    public JacksonJsonMessageConverter jacksonJsonMessageConverter() {
        return new JacksonJsonMessageConverter();
    }
}
