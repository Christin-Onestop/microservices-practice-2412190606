# Week08 服务间同步调用

## 1. 选择一个跨服务业务流程

**（1）业务场景**

本项目选择“创建跑腿任务时验证任务发布者身份”作为跨服务业务流程。学生提交任务时，task-service 需要调用 user-service 查询发布者是否存在，验证通过后才能保存任务。

**（2）服务调用关系**

- 调用方：task-service
- 被调用方：user-service
- 业务入口：`POST /api/tasks`
- 被调用接口：`GET /api/users/{id}`
- 通信方式：OpenFeign + Nacos 服务发现

**（3）实现思路**

客户端提交创建任务请求后，task-service 通过 OpenFeign 调用 user-service。用户存在时继续保存任务并返回 HTTP 201；用户不存在时返回 HTTP 400；被调用服务不可用时返回 HTTP 503，避免跳过身份验证直接创建任务。

**（4）运行与验证**

后续通过 Docker Compose 启动服务，使用 curl 请求创建任务接口，并检查响应状态码和数据库记录，验证跨服务调用是否符合预期。

**（5）关键结论**

该流程明确了两个微服务之间的职责边界：task-service 负责任务业务，user-service 负责用户信息查询。任务创建依赖用户服务的验证结果，体现了真实的跨服务同步调用场景。

## 2. 使用 OpenFeign

**（1）实现思路**

在 task-service 中引入 Spring Cloud OpenFeign 依赖，通过 `@EnableFeignClients` 启用客户端扫描，创建 `UserServiceFeignClient`，使用服务名 `user-service` 调用 `GET /api/users/{id}`。同时引入 Spring Cloud LoadBalancer，为后续多实例调用提供负载均衡支持。

**（2）异常处理**

配置连接超时 2000ms、读取超时 3000ms。用户不存在时返回 HTTP 400；用户服务不可用或调用超时时返回 HTTP 503；其他远程调用错误返回 HTTP 502，避免依赖服务调用失败后继续创建任务。

**（3）运行命令**

```bash
docker compose up -d --build user-service task-service
```

**（4）验证结果**

使用 curl 调用 `POST /api/tasks`。发布者 ID 为 1 时，接口返回 HTTP 201，任务创建成功，任务 ID 为 6；发布者 ID 为 999999 时，接口返回 HTTP 400，提示用户不存在。

**（5）关键结论**

OpenFeign 已替代原来的 RestTemplate 和手动实例选择逻辑，实现基于服务名的声明式同步调用，并保留了超时配置和异常处理机制。

## 3. 多实例负载均衡

（1）实现思路

将 user-service 部署为两个实例，分别使用宿主机端口 8081 和 18082，容器内部端口均为 8081。两个实例使用相同的 Spring 应用名称 user-service，并注册到 Nacos 的 CAMPUSRUNNER_GROUP 分组中。task-service 通过 OpenFeign 和 Spring Cloud LoadBalancer 根据服务名调用用户服务。

（2）实例验证

通过 Docker Compose 启动两个用户服务实例，并在 UserController 中增加请求日志，记录处理请求的容器 HOSTNAME。

（3）验证命令

```bash
docker compose up -d --build user-service user-service-2

docker compose ps user-service user-service-2

docker compose logs --since=3m user-service user-service-2 | grep "处理实例"

## 4. 测试与故障处理

（1）单元测试

使用 JUnit 5 和 Mockito 对 UserServiceClient 进行测试，覆盖正常调用、用户不存在、用户服务返回 503、远程调用超时四种情况。测试全部通过，Maven 返回 BUILD SUCCESS。

（2）端到端测试

编写 scripts/e2e-test.sh，验证 task-service 与 user-service 的实际协作，并模拟用户服务不可用的情况。

运行命令：

```bash
./scripts/e2e-test.sh