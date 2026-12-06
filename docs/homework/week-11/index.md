# Week 11：RabbitMQ 消息队列与领域事件

## 1. 设计领域事件

### 实现思路

选择校园跑腿任务发布后的异步通知作为业务场景。学生成功发布任务后，由 task-service 产生 TaskPublished 领域事件，通过 RabbitMQ 将事件发送给 user-service。消费者接收事件后记录新任务通知日志，实现任务创建与通知处理之间的异步解耦。

事件设计如下：

- 事件名称：TaskPublished
- 生产者：task-service
- 消费者：user-service
- Exchange：campusrunner.task.exchange
- Queue：campusrunner.user.task-published.queue
- Routing Key：task.published
- 消息格式：JSON

消息示例及完整设计见 `docs/messaging.md`。

### 当前结果

已完成领域事件名称、生产者、消费者、Exchange、Queue、Routing Key 和 JSON 消息格式设计，为后续 RabbitMQ 集成提供依据。

## 2. 集成 RabbitMQ 并实现消息收发

### 实现思路

使用 Docker Compose 部署 RabbitMQ，并在 task-service 和 user-service 中引入 Spring AMQP 依赖。

task-service 在任务成功保存后生成 TaskPublished 事件，通过 RabbitTemplate 将 JSON 消息发送到 Topic Exchange。

user-service 声明持久化队列和消息绑定关系，使用 `@RabbitListener` 监听队列。当收到任务发布事件后，解析消息内容并记录通知日志。

消息传递流程：

1. 学生通过 task-service 发布跑腿任务。
2. task-service 保存任务并生成 TaskPublished 事件。
3. RabbitTemplate 将事件发送到 RabbitMQ。
4. RabbitMQ 根据 Routing Key 将消息路由到指定队列。
5. user-service 消费消息并记录通知日志。

### 运行命令

启动 RabbitMQ：

```bash
docker compose up -d rabbitmq
```

重新构建并启动相关服务：

```bash
docker compose up -d --build --force-recreate \
  task-service user-service user-service-2
```

执行端到端消息测试：

```bash
./scripts/message-test.sh
```

查看消费者日志：

```bash
docker compose logs --tail=200 user-service user-service-2
```

### 测试结果

端到端测试结果：

- 管理员登录：PASS
- 获取用户列表：PASS
- 学生登录：PASS
- 发布跑腿任务：PASS
- user-service 消费 TaskPublished 事件：PASS

最终测试结果：**5 PASS / 0 FAIL**。

RabbitMQ 队列检查结果显示：

- 队列名称：`campusrunner.user.task-published.queue`
- 消息等待数量：0
- 未确认消息数量：0
- 消费者数量：2

消费者日志成功输出任务发布通知，包含 eventId、taskId、publisherId、title 和 reward 等信息，证明消息已成功发送、路由和消费。

### 当前结果

已完成 RabbitMQ 的 Docker Compose 部署，实现 task-service 消息生产和 user-service 消息消费，并通过端到端测试验证了跨服务异步消息通信。

## 3. 可观察证据

### 实现思路

通过 RabbitMQ 管理界面、微服务运行日志和 API 端到端测试，观察和验证跨服务异步消息通信过程。

主要证据包括：

1. RabbitMQ 队列状态：检查 `campusrunner.user.task-published.queue` 是否正常运行，以及消费者数量。
2. 服务消费日志：查看 user-service 和 user-service-2 的运行日志，确认 TaskPublished 事件被成功消费。
3. API 测试结果：执行自动化测试脚本，验证任务发布后 RabbitMQ 能够将事件发送给消费者并完成异步处理。

### 运行命令

查看 RabbitMQ 队列：

```bash
docker compose ps rabbitmq
```

查看消费者日志：

```bash
docker compose logs --tail=200 user-service user-service-2
```

筛选消息消费记录：

```bash
docker compose logs --tail=200 user-service user-service-2 \
  | grep -E '收到任务发布通知|TaskPublished'
```

执行端到端测试：

```bash
./scripts/message-test.sh
```

### 验证结果

1. RabbitMQ 管理界面显示业务队列 `campusrunner.user.task-published.queue` 状态为 running，Consumers 数量为 2，Ready 和 Unacked 均为 0。
2. user-service-2 日志成功输出 TaskPublished 事件消费记录，包含 eventId、taskId、publisherId、title 和 reward 等信息。
3. 自动化测试成功创建任务 ID 20，并验证 user-service 成功消费对应的 TaskPublished 事件。

最终测试结果：**5 PASS / 0 FAIL**。

相关截图保存在 `docs/homework/week-11/screenshots/` 目录中。

## 4. 测试

### 实现思路

使用 `scripts/message-test.sh` 编写 RabbitMQ 异步消息流程的自动化测试。脚本通过 API 完成管理员登录、获取用户列表、学生登录和任务发布，并检查 user-service 是否成功消费 TaskPublished 事件。

测试过程中自动获取学生 ID 和新创建的任务 ID，通过检查消费者日志确认消息消费结果，减少人工验证操作。

### 运行命令

检查脚本语法：

```bash
bash -n scripts/message-test.sh
```

执行自动化测试：

```bash
./scripts/message-test.sh
```

### 测试结果

脚本语法检查通过，具备可执行权限。

端到端测试包含以下五项：

1. 管理员登录：PASS
2. 获取用户列表：PASS
3. 学生登录：PASS
4. 发布跑腿任务：PASS
5. user-service 消费 TaskPublished 事件：PASS

最终测试结果：**5 PASS / 0 FAIL**。

测试证明任务发布 API 能够正常工作，RabbitMQ 能够完成消息路由，user-service 能够成功消费任务发布事件。

测试脚本位置：`scripts/message-test.sh`。