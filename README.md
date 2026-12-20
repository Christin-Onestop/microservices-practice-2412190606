# CampusRunner 微服务实践课程仓库

- 课程：微服务架构
- 姓名：田漪婷
- 学号：2412190606
- 项目名称：**CampusRunner（校园跑腿服务平台）**

本仓库记录 CampusRunner 从单体应用逐步演进为 Spring Cloud 微服务架构的全部迭代，包含源码、Docker Compose 编排、验证脚本与各周文档。

## 一、项目简介

CampusRunner 是一个帮助大学生发布校园跑腿需求、让有意愿的学生接单并获得赏金的平台，典型场景包括代取快递、代买餐食、代送文件、代还图书等。

| 角色 | 说明 | 主要需求 |
|---|---|---|
| 学生（发单方） | 有跑腿需求的学生 | 发布任务、支付赏金、查看进度、确认完成、评价 |
| 跑腿员（接单方） | 愿意接单赚赏金的学生 | 浏览任务、抢单、上传凭证、查看收益 |
| 平台管理员 | 平台运营与管理人员 | 用户管理、任务审核、纠纷处理、数据统计 |

## 二、当前实现状态（截至 week-12）

### 已实现

- `monolith/`：第 3～5 周的单体应用（用户、任务实体，JPA + MySQL，创建/查询/抢单接口，Dockerfile），保留作为演进对照。
- 微服务拆分：`user-service`、`task-service`、`payment-service`、`gateway-service`，每个服务独立 Maven 工程、独立 MySQL 数据库。
- 服务注册与发现：Nacos Discovery（服务分组 `CAMPUSRUNNER_GROUP`）。
- 配置中心与多环境：Nacos Config（`dev` / `test` 两套 Profile 与 Group），`/actuator/info` 展示配置来源与版本，支持 `maintenance-mode` 动态配置。
- 网关：Spring Cloud Gateway（WebFlux），统一暴露 `8080`，路由到三个业务服务。
- 认证鉴权：JWT 登录签发与校验、BCrypt 密码存储、ADMIN 角色校验、清理并重写身份请求头防伪造。
- 访问隔离：Docker Compose 中仅 Gateway 发布宿主机端口，业务服务不再直接对外暴露。
- 跨服务调用：`task-service` 通过 OpenFeign + LoadBalancer 调用 `user-service` 校验发布者是否存在。
- 消息队列：RabbitMQ Topic Exchange 传递 `TaskPublished` 领域事件，`task-service` 生产、`user-service` 消费。
- 实例扩容与负载均衡：`user-service` 双实例、`task-service` 通过 `--scale` 多实例，共享同一数据库，响应头 `X-Task-Service-Instance` 标识处理实例。
- 验证脚本：`scripts/` 下的鉴权、配置中心、消息、扩容等测试脚本。

### 尚未实现（后续迭代计划）

- 完整业务闭环：任务抢单/状态流转、订单模型、赏金冻结/解冻/结算、确认完成、退款、超时处理。
- 通知、评价、信用分、纠纷/申诉、管理后台等模块（RabbitMQ 目前仅验证事件投递与消费，不落库）。
- 缓存与分布式锁（Redis）、熔断限流（Resilience4j）、分布式事务（Seata/本地消息表）。
- 可观测性：Prometheus、Grafana、Micrometer Tracing、Zipkin。
- 真实第三方支付、短信/推送等不属于课程实现范围。

## 三、技术栈

| 类别 | 选型 |
|---|---|
| 语言与框架 | Java 25、Spring Boot 4.0.8、Spring Cloud 2025.1.0 |
| 微服务治理 | Spring Cloud Alibaba 2025.1.0.0（Nacos Discovery + Config） |
| 网关 | Spring Cloud Gateway WebFlux、LoadBalancer |
| 服务调用 | OpenFeign；`RestTemplate`（`monolith` 阶段） |
| 认证安全 | JJWT 0.12.6、Spring Security（BCrypt） |
| 消息 | Spring AMQP、RabbitMQ 4.3.6（management） |
| 持久化 | Spring Data JPA、MySQL 8.4.11（H2 用于测试） |
| 注册/配置中心 | Nacos Server v3.2.4（开启鉴权） |
| 构建部署 | Maven Wrapper、Docker 多阶段构建、Docker Compose |

## 四、总体架构

```mermaid
flowchart TD
    Client[客户端 / curl] -->|HTTP :8080 + Bearer JWT| GW[gateway-service :8080<br/>JWT 校验 · 路由 · 身份头重写]

    GW -->|/api/auth/**<br/>/api/users/**<br/>/api/admin/**| US1[user-service :8081]
    GW -->|lb://user-service| US2[user-service-2 :8081]
    GW -->|lb://task-service| TS[task-service :8082<br/>可 --scale 多实例]
    GW -->|lb://payment-service| PS[payment-service :8083]

    TS -->|OpenFeign GET /api/users/{id}| US1
    TS -->|OpenFeign GET /api/users/{id}| US2
    TS -->|发布 TaskPublished 事件| MQ[(RabbitMQ<br/>campusrunner.task.exchange)]
    MQ -->|路由键 task.published| US1
    MQ -->|队列 campusrunner.user.task-published.queue| US2

    US1 --> UDB[(MySQL<br/>campusrunner_user_db)]
    US2 --> UDB
    TS --> TDB[(MySQL<br/>campusrunner_task_db)]
    PS --> PDB[(MySQL<br/>campusrunner_payment_db)]

    NACOS[Nacos :8848 / 控制台 :8080→18081] -.->|注册发现 + 配置| GW
    NACOS -.-> US1
    NACOS -.-> US2
    NACOS -.-> TS
    NACOS -.-> PS
```

## 五、目录结构

```text
.
├── README.md
├── compose.yaml                  # 当前完整微服务编排
├── compose.yaml.week09.bak       # 历史备份（网关/鉴权改造前）
├── compose.yaml.week12-backup    # 历史备份（扩容改造前）
├── .env.example                  # 环境变量模板（复制为 .env 后填写）
├── docs/
│   ├── project-proposal.md       # 选题与业务规划
│   ├── microservices-design.md   # 拆分设计
│   ├── service-communication.md  # 跨服务调用设计
│   ├── configuration.md          # Nacos 配置中心与多环境
│   ├── database.md               # 持久化与表设计
│   ├── messaging.md              # RabbitMQ 事件设计
│   ├── security.md               # 网关鉴权设计
│   └── homework/week-01 ~ week-12/  # 各周作业说明与截图
├── monolith/                     # 第 3～5 周单体工程（保留）
├── services/
│   ├── user-service/             # 用户、认证、管理员接口、事件消费
│   ├── task-service/             # 任务发布/查询、Feign 校验、事件生产
│   ├── payment-service/          # 支付记录基础 CRUD
│   └── gateway-service/          # 统一网关、JWT 鉴权
└── scripts/
    ├── auth-test.sh              # 网关鉴权测试
    ├── config-test.sh            # Nacos 配置中心测试
    ├── message-test.sh           # RabbitMQ 事件测试
    ├── scaling-test.sh           # task-service 扩容/故障转移/缩容测试
    ├── smoke-test.sh             # 早期冒烟测试（端口假设已过时，见第十节）
    └── e2e-test.sh               # 早期端到端测试（端口假设已过时，见第十节）
```

## 六、服务清单

| 服务 | 目录 | 容器内端口 | 宿主机端口 | 数据库 | 当前职责 |
|---|---|---:|---:|---|---|
| `gateway-service` | `services/gateway-service` | 8080 | `8080` | 无 | 唯一对外入口；JWT 校验、角色控制、路由转发、身份头防伪造 |
| `user-service`（`user-service` / `user-service-2` 双实例） | `services/user-service` | 8081 | 不发布 | `campusrunner_user_db` / `users` | 登录签发 JWT、用户查询、管理员查看用户列表、消费任务发布事件 |
| `task-service` | `services/task-service` | 8082 | 不发布 | `campusrunner_task_db` / `tasks` | 任务列表/详情/创建；创建前经 Feign 校验发布者；发布事件；支持多实例扩容 |
| `payment-service` | `services/payment-service` | 8083 | 不发布 | `campusrunner_payment_db` / `payments` | 支付记录创建、查询 |
| `app`（单体对照） | `monolith` | 8080 | `18080` | `campusrunner` | 第 3～5 周单体版本（含任务抢单逻辑） |

基础设施：

| 组件 | 镜像 | 宿主机端口 | 说明 |
|---|---|---|---|
| Nacos | `nacos/nacos-server:v3.2.4` | `18081`（控制台）、`18848`（HTTP）、`19848`（gRPC） | standalone，开启鉴权 |
| RabbitMQ | `rabbitmq:4.3.6-management` | `5672`、`15672`（管理台） | 事件消息 |
| MySQL | `mysql:8.4.11` × 4 | 不发布 | 单体库 + 三个服务各自的库容器 |

持久化命名卷：`mysql_data`、`user_db_data`、`task_db_data`、`payment_db_data`、`nacos_data`、`nacos_logs`、`rabbitmq_data`。

## 七、核心机制说明

### 1. 认证与鉴权

1. `POST /api/auth/login` 提交用户名、密码，由 `user-service` 使用 BCrypt 校验后签发 JWT（`sub`、`role`、`iat`、`exp`，默认有效期 3600 秒）。
2. Gateway 的 `JwtAuthenticationFilter` 对其它 `/api/**` 请求校验 `Authorization: Bearer <token>`，缺失或无效返回 `401`。
3. `/api/admin/**` 要求 `role=ADMIN`，否则返回 `403`。
4. Gateway 先移除客户端传入的 `X-User-Id`、`X-Username`、`X-User-Role`、`X-Gateway-User`、`X-Gateway-Role`，再使用校验后的 Token 信息重写身份请求头。
5. 演示账号：启动 `user-service` 时由 `DemoUserInitializer` 创建 `student01`（`STUDENT`）与 `admin01`（`ADMIN`），密码取自环境变量 `AUTH_DEMO_STUDENT_PASSWORD`、`AUTH_DEMO_ADMIN_PASSWORD`。

### 2. 跨服务调用（创建任务校验发布者）

- 调用方 `task-service` → 被调用方 `user-service`，`@FeignClient(name = "user-service")` + Nacos 服务发现 + LoadBalancer。
- 业务入口 `POST /api/tasks`：先校验标题、赏金、发布者 ID，再调用 `GET /api/users/{id}` 验证发布者。
- 用户不存在返回 `404`；`user-service` 无可用实例或调用超时/不可用返回 `503`；其它下游异常返回 `502`。校验失败时不会保存任务。

### 3. RabbitMQ 领域事件

| 项目 | 值 |
|---|---|
| 事件 | `TaskPublished`（`eventType=TaskPublished`，JSON） |
| 生产者 | `task-service`（任务保存成功后发布，发送异常仅记录日志不影响主流程） |
| 消费者 | `user-service`（`TaskPublishedListener` 记录消费日志） |
| Exchange | `campusrunner.task.exchange`（Topic，持久化） |
| Routing Key | `task.published` |
| Queue | `campusrunner.user.task-published.queue`（持久化） |

消息 JSON 字段：`eventId`、`eventType`、`occurredAt`、`taskId`、`publisherId`、`title`、`reward`。

### 4. 配置中心与多环境

- 每个服务通过 `spring.config.import: optional:nacos:<服务名>-<profile>.yaml?refreshEnabled=true` 导入配置。
- 环境由 `SPRING_PROFILES_ACTIVE`（`dev` / `test`）与 `CAMPUSRUNNER_CONFIG_GROUP`（`CAMPUSRUNNER_DEV` / `CAMPUSRUNNER_TEST`）控制。
- Nacos 中的 Data ID：`user-service-dev.yaml`、`task-service-dev.yaml`、`payment-service-dev.yaml`、`gateway-service-dev.yaml`（`test` 同理）。
- `GET /actuator/info` 返回 `campusrunnerConfig.source`（如 `nacos-dev` / `nacos-test`）、`revision`；`user-service` 额外返回 `maintenanceMode`（对应配置项 `campusrunner.config.maintenance-mode`）。
- 数据库密码、JWT 密钥、演示账号密码等敏感信息不放入 Nacos，只通过环境变量注入。

可在 Nacos 控制台为各服务创建如下配置（以 `user-service-dev.yaml` 为例）：

```yaml
campusrunner:
  config:
    source: nacos-dev
    revision: dev-001
    maintenance-mode: false
logging:
  level:
    root: DEBUG
```

### 5. 多实例扩容

- `user-service` 与 `user-service-2` 在编排中静态定义两个副本，共享 `user-db`。
- `task-service` 不设置 `container_name`，可通过 `docker compose up -d --scale task-service=N task-service` 动态扩缩容，共享 `task-db`。
- `InstanceIdentityFilter` 为每个任务服务响应写入 `X-Task-Service-Instance: <容器IP>/<主机名>`，用于验证 Gateway 的请求分配与故障转移。

## 八、接口一览（统一经 Gateway `http://localhost:8080`）

除登录外均需请求头 `Authorization: Bearer <token>`。

| 方法 | 路径 | 网关路由 | 说明 |
|---|---|---|---|
| POST | `/api/auth/login` | user-service | 登录，返回 JWT；无需 Token |
| GET | `/api/users/{id}` | user-service | 查询用户；不存在返回 404 |
| GET | `/api/admin/users` | user-service | 管理员查看用户列表；仅 ADMIN |
| GET | `/api/tasks` | task-service | 任务列表 |
| GET | `/api/tasks/{id}` | task-service | 任务详情；不存在返回 404 |
| POST | `/api/tasks` | task-service | 创建任务：`{title, description, reward, publisherId}`；成功 201 |
| GET | `/api/payments` | payment-service | 支付记录列表 |
| GET | `/api/payments/{id}` | payment-service | 支付记录详情 |
| POST | `/api/payments` | payment-service | 创建支付记录：`{taskId, payerId, payeeId, amount}`；成功 201 |
| GET | `/actuator/health` | 各服务自身 | 健康检查（Gateway 端口亦可访问） |

登录示例：

```bash
curl -sS -X POST http://localhost:8080/api/auth/login \
  -H "Content-Type: application/json" \
  -d '{"username":"student01","password":"<AUTH_DEMO_STUDENT_PASSWORD>"}'
```

创建任务示例：

```bash
curl -i -X POST http://localhost:8080/api/tasks \
  -H "Authorization: Bearer <TOKEN>" \
  -H "Content-Type: application/json" \
  -d '{"title":"代取快递","description":"菜鸟驿站取件","reward":8,"publisherId":1}'
```

> 说明：业务服务（8081/8082/8083）在 Compose 中不发布宿主机端口，只能通过 Gateway 访问；若在容器内调试，可使用 `docker compose exec <service> curl ...`。

## 九、快速开始

### 1. 环境要求

- JDK 25（本地运行测试需要；Docker 构建镜像内已包含）
- Docker Desktop / Docker Engine + Docker Compose v2
- `curl`、`bash`（脚本运行需要，`scaling-test.sh` 另需 `jq`，登录脚本需 `python3`）

### 2. 配置 `.env`

```bash
cp .env.example .env
```

按实际环境替换 `.env` 中所有占位值，重点包括：

| 变量 | 用途 |
|---|---|
| `SPRING_PROFILES_ACTIVE`、`CAMPUSRUNNER_CONFIG_GROUP` | 运行环境（`dev`/`test` 与对应 Group） |
| `JWT_SECRET` | JWT HMAC 密钥（Gateway 与 user-service 共用），需为足够长度的 Base64 随机串 |
| `AUTH_DEMO_STUDENT_PASSWORD`、`AUTH_DEMO_ADMIN_PASSWORD` | 演示账号密码 |
| `NACOS_USERNAME`、`NACOS_PASSWORD`、`NACOS_AUTH_TOKEN`、`NACOS_AUTH_IDENTITY_KEY`、`NACOS_AUTH_IDENTITY_VALUE` | Nacos 鉴权配置 |
| `RABBITMQ_USER`、`RABBITMQ_PASSWORD` | RabbitMQ 账号 |
| `USER_DB_*`、`TASK_DB_*`、`PAYMENT_DB_*`、`MYSQL_*` | 各数据库名称、账号与密码 |

`.env` 已加入 `.gitignore`，请勿提交真实密钥。

### 3. 启动

首次启动先单独启动 Nacos，并访问 `http://localhost:18081` 完成管理员密码初始化：

```bash
docker compose up -d nacos
```

随后启动基础设施与微服务：

```bash
docker compose up -d --build
```

也可以按需启动指定服务：

```bash
docker compose up -d --build mysql rabbitmq nacos \
  user-service user-service-2 task-service payment-service gateway-service
```

> 注意：`task-service`、`payment-service` 未声明对 `nacos` 的依赖，`gateway-service` 仅等待 `nacos` 启动而非健康，请确保 Nacos 已就绪后再访问；各数据库与 RabbitMQ 通过健康检查后再启动对应服务。

查看状态与日志：

```bash
docker compose ps
docker compose logs -f gateway-service user-service task-service payment-service
```

### 4. 验证

```bash
# 网关健康检查
curl -i http://localhost:8080/actuator/health

# 未携带 Token 访问受保护接口，预期 401
curl -i http://localhost:8080/api/tasks
```

再按第八节先登录获取 Token，验证任务、支付与管理员接口。

### 5. 停止与清理

```bash
docker compose down          # 停止并移除容器与网络，保留命名卷数据
docker compose down -v       # 仅在确实需要清空数据库/Nacos/RabbitMQ 数据时使用
```

## 十、测试

### 1. 各服务单元测试（H2 + Mockito，不需要启动 MySQL/Nacos）

在仓库根目录执行：

```bash
# 单体
bash monolith/mvnw -f monolith/pom.xml test

# 用户服务
bash monolith/mvnw -f services/user-service/pom.xml test

# 任务服务
bash monolith/mvnw -f services/task-service/pom.xml test

# 支付服务
bash monolith/mvnw -f services/payment-service/pom.xml test
```

> `gateway-service` 暂无独立单元测试用例。

### 2. 集成验证脚本

以下脚本针对当前 Compose 编排（经 Gateway `8080` 访问、读取 `.env`），需先启动全部服务并配置好 Nacos 配置：

| 脚本 | 用法 | 验证内容 |
|---|---|---|
| `scripts/auth-test.sh` | `bash scripts/auth-test.sh` | 未登录 401、学生登录 200、访问任务 200、学生访问管理接口 403、管理员访问 200 |
| `scripts/config-test.sh` | `bash scripts/config-test.sh dev [true\|false]` | 通过 `docker compose exec` 读取各服务 `/actuator/info`，校验配置来源、revision、user-service 维护模式；`test` 环境同理（`dev` 下 user-service 期望 `dev-002`、其余 `dev-001`；`test` 下均为 `test-001`） |
| `scripts/message-test.sh` | `bash scripts/message-test.sh` | 管理员取用户列表 → 学生发布任务 → 在 user-service 日志中确认消费到对应 `taskId` 的 `TaskPublished` 事件 |
| `scripts/scaling-test.sh` | `bash scripts/scaling-test.sh` | 要求开始时仅 1 个 task-service 实例：单实例基线 → 扩到 2 实例并经 `X-Task-Service-Instance` 验证请求分配 → 停止原实例验证故障转移 → 恢复并缩容至 1 实例验证数据一致性 |

**历史脚本说明（已与当前编排不一致）：**

- `scripts/smoke-test.sh` 直接访问 `http://localhost:8081/8082/8083/actuator/health`；
- `scripts/e2e-test.sh` 直接访问 8082 创建任务，并依赖 `http://localhost:18082` 访问第二个 user-service 实例。

这两个脚本编写于第 6～7 周（服务仍发布宿主机端口时）。第 9 周引入网关与端口隔离后，8081/8082/8083 不再映射到宿主机，`user-service-2` 也未配置 18082 映射，因此**在当前 `compose.yaml` 下不能直接运行**，需要改为经 Gateway 访问（并补充 JWT Token 与管理员角色要求）或临时发布端口后再使用。

## 十一、环境变量速查（`.env.example`）

| 分类 | 变量 |
|---|---|
| 运行环境 | `SPRING_PROFILES_ACTIVE`、`CAMPUSRUNNER_CONFIG_GROUP` |
| 单体数据库 | `MYSQL_DATABASE`、`MYSQL_USER`、`MYSQL_PASSWORD`、`MYSQL_ROOT_PASSWORD` |
| 用户服务数据库 | `USER_DB_NAME`、`USER_DB_USER`、`USER_DB_PASSWORD`、`USER_DB_ROOT_PASSWORD` |
| 任务服务数据库 | `TASK_DB_NAME`、`TASK_DB_USER`、`TASK_DB_PASSWORD`、`TASK_DB_ROOT_PASSWORD` |
| 支付服务数据库 | `PAYMENT_DB_NAME`、`PAYMENT_DB_USER`、`PAYMENT_DB_PASSWORD`、`PAYMENT_DB_ROOT_PASSWORD` |
| Nacos | `NACOS_USERNAME`、`NACOS_PASSWORD`、`NACOS_NAMESPACE`、`NACOS_SERVER_ADDR`、`NACOS_AUTH_TOKEN`、`NACOS_AUTH_IDENTITY_KEY`、`NACOS_AUTH_IDENTITY_VALUE`、`CAMPUSRUNNER_GROUP` |
| 认证 | `JWT_SECRET`、`AUTH_DEMO_STUDENT_PASSWORD`、`AUTH_DEMO_ADMIN_PASSWORD` |
| RabbitMQ | `RABBITMQ_USER`、`RABBITMQ_PASSWORD` |

## 十二、各周演进记录

| 周次 | 主要内容 | 提交日期 |
|---|---|---|
| week-01 | 环境检查与微服务概念回答 | 2026-09-16 |
| week-02 | 选题、业务规划与功能模块设计 | 2026-09-27 |
| week-03 | 搭建单体的 Spring Boot 工程（`/api/hello`、Actuator） | 2026-10-15 |
| week-04 | 单体任务 API（创建、列表、详情、抢单）与分层测试 | 2026-10-25 |
| week-05 | 单体 Docker 化与 MySQL 持久化 | 2026-10-25 |
| week-06 | 拆分 user/task/payment 三个服务、独立数据库、跨服务调用 | 2026-11-02 |
| week-07 | Nacos 服务注册与发现 | 2026-11-08 |
| week-08 | OpenFeign 声明式调用与 LoadBalancer 负载均衡 | 2026-11-15 |
| week-09 | Gateway 网关、JWT 认证鉴权、业务服务端口隔离 | 2026-11-22 |
| week-10 | Nacos Config 配置中心与 dev/test 多环境、动态刷新 | 2026-11-29 |
| week-11 | RabbitMQ `TaskPublished` 领域事件 | 2026-12-06 |
| week-12 | task-service 多实例扩容、故障转移与缩容一致性验证 | 2026-12-13 |

各周详细说明与截图见 `docs/homework/week-*/index.md`。

## 十三、已知限制与后续计划

- **业务链路不完整**：`task-service` 仅支持创建与查询（状态固定为 `OPEN`），`monolith` 中的抢单等逻辑尚未迁移到微服务；`payment-service` 仅有支付记录基础 CRUD，尚无赏金冻结、解冻、结算、退款；无订单、通知、评价、信用分、管理后台等模块。
- **消息仅做投递验证**：`user-service` 消费 `TaskPublished` 后只写日志，未持久化通知；未引入死信队列或可靠消息表。
- **可靠性组件缺失**：未引入 Redis 缓存/分布式锁、Resilience4j 熔断限流、Seata 分布式事务。
- **可观测性不足**：仅有 Actuator `health`/`info`，未接入 Prometheus、Grafana、Zipkin。
- **历史脚本与备份**：`smoke-test.sh`、`e2e-test.sh` 需按当前网关架构调整；根目录 `compose.yaml.week09.bak`、`compose.yaml.week12-backup` 为历史备份文件。
- **后续方向**：补齐抢单→订单→支付→确认→评价业务闭环，引入 Redis 分布式锁与缓存、Resilience4j 容错、Seata/本地消息表、Prometheus + Grafana + 链路追踪，并持续完善测试与文档。
