# 服务注册与发现

### 1. Nacos 服务部署与初始化

本周使用 Docker Compose 部署 Nacos 3.2.4，采用 standalone 单机模式，并开启身份认证。为避免与本机已有服务端口冲突，将 Nacos 控制台映射至宿主机 18081 端口，HTTP 服务映射至 18848 端口，gRPC 服务映射至 19848 端口。

通过 Docker 数据卷持久化 Nacos 数据和日志，并将鉴权 Token、身份标识等敏感配置保存在项目根目录的 `.env` 文件中，避免将真实密钥提交到 GitHub。

部署完成后，Nacos 容器正常运行，可以通过 `http://localhost:18081` 访问控制台，并已按照首次访问页面提示完成管理员密码初始化。

#### 2.1 Maven 依赖管理与版本验证

三个业务微服务均引入了 Spring Cloud Alibaba Nacos Discovery Starter，并通过 `spring-cloud-alibaba-dependencies` BOM 统一管理依赖版本。

使用 Maven `dependency:tree` 检查依赖关系，三个服务均成功解析依赖，结果如下：

- Spring Cloud Alibaba Discovery Starter：2025.1.0.0
- Nacos Client：3.1.1

三个项目均显示 `BUILD SUCCESS`，说明 Nacos 服务发现依赖配置正确，且没有手动覆盖 Nacos Client 版本。

### 2. 配置隔离与环境变量管理

三个业务微服务统一通过环境变量读取 Nacos 注册中心地址和认证信息。Docker Compose 中将 Nacos 地址配置为 `nacos:8848`，并通过 `.env` 管理管理员用户名、密码及其他敏感配置。

三个服务统一使用 `CAMPUSRUNNER_GROUP` 分组，并使用默认 `public` 命名空间，保证参与跨服务调用的服务处于相同的注册范围。

检查确认，user-service、task-service 和 payment-service 均已配置 Nacos 地址、认证信息、命名空间和分组，原有数据库配置及服务端口保持不变。

### 3. 服务发现调用与正常业务验证

task-service 通过 `DiscoveryClient.getInstances("user-service")` 获取用户服务实例，并使用发现到的实例地址调用原有的 `/api/users/{id}` 接口。每次业务请求都会重新获取服务实例，不再依赖固定 IP 或 URL。

首先访问 `http://localhost:8082/actuator/health`，返回 HTTP 200，整体状态为 UP，DiscoveryClient 成功发现三个业务服务。

随后使用以下请求验证任务创建：

```bash
curl -i -X POST http://localhost:8082/api/tasks \
  -H "Content-Type: application/json" \
  -d '{
    "title": "Nacos服务发现验证",
    "description": "验证task-service通过Nacos调用user-service",
    "reward": 8,
    "publisherId": 1
  }'
```

实际返回 HTTP 201 Created，任务 ID 为 3，发布者 ID 为 1，任务状态为 OPEN。说明用户校验成功，跨服务调用正常，任务也成功保存到数据库。

### 4. 服务下线与恢复验证

本次实验通过停止和恢复 user-service，验证 Nacos 服务发现机制在服务异常情况下的表现。

**（1）正常运行阶段**

user-service 正常运行，task-service 通过 Nacos 发现用户服务实例。发送任务创建请求，返回 HTTP 201，任务创建成功。实验开始时，task 数据库中共有 4 条任务记录。

**（2）服务下线阶段**

执行 `docker compose stop user-service` 停止用户服务。随后通过 task-service 创建任务，接口返回 HTTP 503 Service Unavailable，表示当前没有可用的用户服务实例。再次查询 task 数据库，任务数量仍为 4，说明任务没有被错误保存。

**（3）服务恢复阶段**

执行 `docker compose start user-service` 恢复用户服务。Actuator 健康检查返回 HTTP 200，状态为 UP；Nacos 控制台中 user-service 的健康实例数重新恢复为 1。

再次发送任务创建请求，接口返回 HTTP 201，创建成功，任务 ID 为 5。数据库记录数量从 4 增加到 5，说明跨服务调用恢复正常。

**（4）相关机制说明**

SDK 连接存活表示客户端与 Nacos 服务端之间的通信连接状态正常；Nacos 注册实例状态反映服务实例是否可用，受到心跳、健康检查和实例类型等机制影响；Actuator health 反映 Spring Boot 应用自身及其依赖组件的健康状况。三者关注点不同，Actuator 状态变为 DOWN 并不意味着 Nacos 一定会立即自动摘除该实例，需要结合注册实例的健康检查和心跳机制判断。

### 5. 脚本、测试与 README

**（1）更新冒烟测试脚本**

原有冒烟测试脚本只能检查 user-service、task-service 和 payment-service 的 Actuator 健康状态。本次作业将在此基础上增加 Nacos 控制台 HTTP 检查，使用实际映射地址 `http://localhost:18081`，并继续检查三个业务服务的健康状态。任何一项检查失败，脚本都返回非零退出状态，方便快速发现部署问题。

需要说明的是，Nacos 控制台能够访问只代表控制台 HTTP 服务可用，不能代替跨服务业务调用验证。

**（2）检查微服务测试配置**

检查了 user-service、task-service 和 payment-service 的 Maven 依赖及测试目录。目前三个服务均有测试类，其中 task-service 还包含用户服务客户端的空实例测试。但尚未发现 H2 测试数据库依赖和独立的测试环境配置。

为 user-service、task-service 和 payment-service 分别添加 H2 内存数据库依赖及 Spring Data JPA 测试支持。三个服务均新增 Repository 持久化测试，验证实体数据能够保存并根据 ID 查询。

测试环境使用 H2 内存数据库，并在 JPA 测试中关闭 Nacos 服务发现；原有业务单元测试继续使用 Mockito 模拟 Repository 或远程服务调用，不需要连接真实 MySQL 和 Nacos。

分别执行三个服务的 Maven 测试命令，均返回 BUILD SUCCESS，说明原有单元测试和新增的持久化测试均通过。