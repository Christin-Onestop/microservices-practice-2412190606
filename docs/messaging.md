# CampusRunner 消息事件设计

## 1. 业务场景

学生成功发布校园跑腿任务后，系统需要产生一条新任务通知。

如果 task-service 直接同步调用 user-service 处理通知，会增加服务之间的调用依赖。因此，本项目使用 RabbitMQ 传递领域事件，将任务发布与通知处理解耦。

## 2. 领域事件定义

| 项目 | 内容 |
|---|---|
| 事件名称 | TaskPublished |
| 事件类型 | task.published |
| 生产者服务 | task-service |
| 消费者服务 | user-service |
| 触发时机 | 跑腿任务成功创建后 |
| 业务用途 | 通知用户有新的跑腿任务 |

## 3. RabbitMQ 拓扑设计

| 项目 | 名称 |
|---|---|
| Exchange | campusrunner.task.exchange |
| Exchange 类型 | Topic |
| Queue | campusrunner.user.task-published.queue |
| Routing Key | task.published |
| 消息格式 | JSON |

消息由 task-service 发送到 Topic Exchange，再根据 Routing Key 路由到 user-service 监听的业务队列。

## 4. 消息 JSON 示例

```json
{
  "eventId": "evt-20261204-001",
  "eventType": "TaskPublished",
  "occurredAt": "2026-12-04T14:00:00",
  "taskId": 101,
  "publisherId": 1,
  "title": "代取快递",
  "reward": 5.00
}