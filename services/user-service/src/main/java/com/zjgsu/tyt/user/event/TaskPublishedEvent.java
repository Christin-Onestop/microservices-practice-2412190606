package com.zjgsu.tyt.user.event;

import java.math.BigDecimal;
import java.time.LocalDateTime;

public record TaskPublishedEvent(
        String eventId,
        String eventType,
        LocalDateTime occurredAt,
        Long taskId,
        Long publisherId,
        String title,
        BigDecimal reward
) {
}
