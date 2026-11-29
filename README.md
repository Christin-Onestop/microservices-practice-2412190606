# 微服务实践课程仓库

- 课程：微服务架构
- 姓名：田漪婷
- 学号：2412190606
- 仓库用途：本仓库用于完成微服务课程的全部作业，包括需求分析、项目实现、测试、部署和文档整理。

## 项目概要

- **项目名称：** CampusRunner（校园跑腿服务平台）
- **项目简介：** 一个帮助大学生发布校园跑腿需求，并让有意愿的学生承接任务、获得兼职收入的平台。
- **业务背景：** 大学生经常需要代取快递、代买饭、代送文件，但缺少统一、可信的平台。
- **实际问题：** 需求信息分散在微信群中，接单效率较低，且缺少支付保障和信用评价机制。
- **目标用户：** 有跑腿需求的学生、希望兼职接单的跑腿员，以及负责平台运营的管理员。

主要用户需求：

- **发单：** 发布任务、支付赏金、查看任务进度、确认完成和评价。
- **接单：** 浏览并承接任务、上传任务进度或完成凭证、查看收益。
- **管理：** 审核任务、处理纠纷、管理用户和查看数据统计。

## 开发环境与运行要求

当前阶段的后端工程位于仓库根目录的 `monolith/` 中。

- **Java：** JDK 25
- **Spring Boot：** 4.0.8
- **构建工具：** Maven Wrapper（使用项目自带的 `mvnw` 脚本）
- **应用端口：** 8080
- **配置文件：** `monolith/src/main/resources/application.yml`

检查 Java 版本：

```bash
java -version
```

请确保命令输出的 Java 版本为 25。项目提供 Maven Wrapper，通常不需要另外安装 Maven。

## 项目结构

```text
.
├── README.md
├── docs/
│   └── project-proposal.md
└── monolith/
    ├── pom.xml
    ├── mvnw
    ├── mvnw.cmd
    └── src/
        ├── main/
        │   ├── java/
        │   └── resources/
        │       └── application.yml
        └── test/
            └── java/
```

## 启动与测试

以下命令均从仓库根目录执行。

### 启动应用

```bash
cd monolith
./mvnw spring-boot:run
```

应用启动后，默认监听 `http://localhost:8080`。请保持启动终端运行，再通过浏览器或 `curl` 访问接口。

Windows PowerShell 可在 `monolith/` 目录下运行：

```powershell
.\mvnw.cmd spring-boot:run
```

### 运行测试

在仓库根目录执行：

```bash
cd monolith
./mvnw test
```

测试通过时，Maven 应输出 `BUILD SUCCESS`。当前的 `MonolithApplicationTests` 使用 `@SpringBootTest` 和 `contextLoads` 测试方法，验证 Spring 应用上下文能够正常加载。

### 停止应用

在运行 `spring-boot:run` 的终端中按 `Ctrl + C`。

## 运行状态接口

### 问候接口

- **请求方法：** `GET`
- **访问地址：** `http://localhost:8080/api/hello`
- **用途：** 验证自定义 HTTP 接口可以正常访问。
- **预期响应正文：**

```text
CampusRunner is running!
```

使用 `curl` 验证：

```bash
curl -i http://localhost:8080/api/hello
```

### 跑腿任务列表

curl -i http://localhost:8080/api/tasks

任务列表以 JSON 数组形式返回；如果尚无任务，预期返回空数组 []。

### 健康检查接口

- **请求方法：** `GET`
- **访问地址：** `http://localhost:8080/actuator/health`
- **用途：** 检查 Spring Boot 应用健康状态。
- **预期结果：** 返回 JSON，且其中的 `status` 字段为 `UP`。

使用 `curl` 验证：

```bash
curl -i http://localhost:8080/actuator/health
```

当前配置会暴露 Actuator 的 `health` 和 `info` Web 端点。健康检查的详细响应可能包含磁盘空间等组件状态。

## 项目功能与总体目标

以下是 CampusRunner 的**整体规划目标**，并不代表这些功能已经在当前版本中实现。

- 完成校园跑腿最小业务闭环：注册登录 → 发布任务 → 抢单 → 创建订单 → 模拟支付 → 完成确认。
- 逐步进行微服务拆分：用户、任务、订单、支付、通知等服务，以及 API 网关。
- 完成服务治理：Nacos、Gateway、OpenFeign、LoadBalancer、Resilience4j。
- 探索分布式能力：RabbitMQ/Kafka、Seata/本地消息表、Redis 分布式锁。
- 完成可观测与部署：Zipkin、Prometheus、Grafana、Docker Compose。

### 适用场景

校园内代取快递、代买餐食、代送物品、代还图书等。适用于快递集中到达、天气恶劣、课程冲突、考试周等学生不便亲自处理事务的场景，也适用于校园内小团队或学生组织内部的互助跑腿场景。

### 主要用户角色及需求

| 角色 | 说明 | 主要需求 |
|---|---|---|
| 学生（发单方） | 有跑腿需求的学生 | 发布任务、支付、查看进度、确认完成、评价 |
| 跑腿员（接单方） | 愿意接单赚赏金的学生 | 浏览任务、抢单、上传凭证、查看收益 |
| 平台管理员 | 平台运营与管理人员 | 用户管理、任务审核、纠纷处理、数据统计 |

### 计划中的功能模块

- **用户模块：** 注册、登录、退出、校园认证（模拟）、个人信息管理、角色切换（发单/接单）、联系方式管理、信用分查询、收货/送达地址管理。
- **任务模块：** 发布任务、任务分类、设置赏金、任务大厅、搜索与筛选、任务详情、抢单/接单、任务状态流转、上传完成凭证、取消任务、任务超时处理。
- **订单模块：** 订单创建、订单状态管理、订单查询、订单详情、超时未支付取消、超时未确认自动确认、取消/退款记录、纠纷记录。
- **支付模块：** 模拟支付、模拟钱包、支付冻结、支付解冻、退款、交易流水、收益查询、提现（模拟）。
- **通知模块：** 站内信、任务状态变更通知、抢单通知、支付结果通知、超时提醒、系统公告、评价提醒。
- **评价模块：** 双向评价、评分、文字评价、评价列表、信用分计算、举报与申诉。
- **管理模块：** 用户管理、任务审核、分类管理、纠纷处理、数据统计、公告管理、信用体系管理、运营报表。

### 核心业务流程（规划）

```mermaid
sequenceDiagram
    participant S as 学生(发单方)
    participant G as API网关
    participant U as 用户服务
    participant T as 任务服务
    participant P as 支付服务
    participant R as 跑腿员
    participant N as 通知服务
    participant E as 评价服务

    S->>G: 发布任务并支付赏金
    G->>U: 校验用户身份
    U-->>G: 身份有效
    G->>T: 创建任务
    T->>P: 请求冻结赏金
    P-->>T: 冻结成功
    T->>N: 发送任务发布通知
    N-->>R: 推送新任务
    R->>G: 抢单
    G->>T: 抢单请求
    T-->>R: 抢单成功，任务进入进行中
    R->>T: 完成任务并上传凭证
    T->>N: 通知发单方确认
    N-->>S: 待确认通知
    S->>G: 确认完成
    G->>T: 确认完成
    T->>P: 解冻赏金并转账给跑腿员
    P-->>T: 转账成功
    T->>E: 触发评价
    E-->>S: 邀请评价跑腿员
    E-->>R: 邀请评价发单方
```

## 当前实现状态

### 当前阶段已实现

- Spring Boot 工程初始化，工程位于 `monolith/`。
- 使用 Java 25、Spring Boot 4.0.8 和 Maven Wrapper。
- 使用 `application.yml` 配置应用名称、端口及 Actuator 端点。
- 提供 `GET /api/hello` 问候接口。
- 提供 `GET /actuator/health` 健康检查接口。
- 使用 `@SpringBootTest` 的 `contextLoads` 测试验证 Spring 应用上下文。
- 已运行 `./mvnw test`，并确认测试结果为 `BUILD SUCCESS`。

### 当前尚未实现的业务能力

当前版本主要用于验证工程能够启动、接口能够访问以及测试能够通过，**尚未实现 CampusRunner 的核心业务功能**，包括：

- 用户注册、登录、校园认证和角色管理。
- 跑腿任务发布、任务浏览、抢单及任务状态流转。
- 订单创建、订单管理和订单超时处理。
- 模拟支付、赏金冻结与解冻、退款和交易流水。
- 站内通知、任务状态通知和超时提醒。
- 双向评价、信用分计算、举报与申诉。
- 管理员后台、任务审核、纠纷处理和数据统计。
- 业务实体、Service、Repository、数据库持久化。
- 微服务拆分、API 网关、服务注册发现、消息队列、分布式事务和 Docker Compose 编排。

以上内容是后续迭代计划，不属于当前阶段的已交付功能。

## 暂不实现内容

- 真实第三方支付对接（微信/支付宝）。
- 真实短信、邮件、推送通知。
- 真实地图导航、定位、骑手轨迹。
- 跨校服务、多校区复杂调度。
- 复杂推荐算法、智能定价、风控模型。
- 高并发、海量数据下的性能优化。
- Kubernetes 生产级集群部署。

## 后续可扩展方向

- **服务拆分：** 从单体逐步拆分为用户服务、任务服务、订单服务、支付服务、通知服务、评价服务。
- **服务治理：** Nacos Discovery 服务注册发现、Nacos Config 配置中心、Spring Cloud Gateway 网关、LoadBalancer 负载均衡、OpenFeign 声明式调用、Resilience4j 断路器。
- **消息：** RabbitMQ / Kafka 实现异步通知、任务状态变更、超时延迟消息和服务解耦。
- **事务：** Seata 分布式事务，保证支付、订单、任务状态一致性。
- **缓存：** Redis 缓存热门任务、用户信用分，并通过分布式锁处理并发抢单。
- **监控：** Prometheus + Grafana + Micrometer Tracing + Zipkin，实现指标监控与链路追踪。
- **部署：** Docker Compose 本地编排，后续可扩展 Kubernetes、CI/CD、蓝绿部署。
- **安全：** API 网关鉴权、服务间加密通信、零信任架构、操作审计。

## 运行方式

### 启动单体应用

cd monolith
./mvnw spring-boot:run

### 验证接口

- GET http://localhost:8080/api/hello
- GET http://localhost:8080/actuator/health

默认端口为 8080。如需修改端口，可在 `monolith/src/main/resources/application.yml` 中调整 `server.port`。

## Docker Compose 部署

### 环境要求

- Docker Desktop，且 Docker Engine 正常运行。
- Docker Compose v2 或兼容版本。
- 项目使用 Java 25 和 Maven 构建；Docker 多阶段构建会在容器内完成应用打包。

### 配置环境变量

首次运行时，在项目根目录执行：

```bash
cp .env.example .env
```

根据本地环境修改 `.env` 中的数据库用户名、密码、数据库名称和应用端口。还需要设置 JWT 密钥、演示账号密码、Nacos 认证信息以及运行环境。`.env.example` 中的 `CHANGE_ME` 均为占位值，首次运行前必须替换为自己的配置。

主要环境变量说明：

| 变量 | 用途 | 示例值 |
|---|---|---|
| `SPRING_PROFILES_ACTIVE` | Spring 运行环境 | `dev` 或 `test` |
| `CAMPUSRUNNER_CONFIG_GROUP` | Nacos 配置分组 | `CAMPUSRUNNER_DEV` 或 `CAMPUSRUNNER_TEST` |
| `JWT_SECRET` | JWT 签名密钥 | 本地自行生成的随机密钥 |
| `AUTH_DEMO_STUDENT_PASSWORD` | 演示学生账号密码 | 本地自行设置 |
| `AUTH_DEMO_ADMIN_PASSWORD` | 演示管理员账号密码 | 本地自行设置 |
| `NACOS_PASSWORD`、`NACOS_AUTH_TOKEN` | Nacos 认证凭据 | 本地自行设置 |

本地配置步骤：

1. 复制 `.env.example` 为 `.env`。
2. 将所有 `CHANGE_ME` 占位值替换为自己的配置，尤其是 JWT 密钥、账号密码和 Nacos 认证凭据。
3. 根据运行目的设置 `SPRING_PROFILES_ACTIVE` 和 `CAMPUSRUNNER_CONFIG_GROUP`。
4. 执行 `docker compose up -d --build` 启动服务。

真实密码和密钥只保存在本地 `.env` 文件中，不要提交到 Git 仓库。

### 构建并启动

在项目根目录执行：

```bash
docker compose up -d --build
```

查看服务状态：

```bash
docker compose ps
```

查看应用日志：

```bash
docker compose logs -f app
```

按 `Ctrl + C` 可退出日志查看，不会停止容器。

### 接口验证

健康检查：

```bash
curl -i http://localhost:8080/actuator/health
```

查询任务列表：

```bash
curl -i http://localhost:8080/api/tasks
```

查询指定任务：

```bash
curl -i http://localhost:8080/api/tasks/1
```

以上任务查询示例中的 ID 需要对应数据库中实际存在的任务记录。

### 停止服务

停止并移除容器和 Compose 网络：

```bash
docker compose down
```

MySQL 数据保存在命名卷 `mysql_data` 中。普通的 `docker compose down` 不会删除该数据卷；不要使用 `docker compose down -v`，除非确实要删除持久化数据。

### 配置文件说明

- `compose.yaml`：定义 Spring Boot 应用和 MySQL 服务、端口映射、环境变量、健康检查及数据卷。
- `monolith/Dockerfile`：使用多阶段构建生成并运行 Spring Boot JAR。
- `monolith/.dockerignore`：排除构建产物、IDE 配置和环境变量文件等不需要的内容。
- `.env.example`：环境变量模板。
- `.env`：本地环境配置，不应提交到版本控制。

### 验证结果

本次部署验证中，应用和 MySQL 容器均正常运行，MySQL 健康检查通过。健康检查接口返回 HTTP 200，任务列表和单条任务查询接口均返回 HTTP 200。执行 `docker compose down` 并重新启动后，之前创建的任务仍然可以查询，验证了 MySQL 命名卷的数据持久化能力。

## 微服务注册发现与测试

### 1. 环境准备

项目使用 Docker Compose 部署 Nacos 和三个业务微服务。启动前需要确保 Docker Engine 和 Docker Compose 正常运行。

首次运行时，在仓库根目录执行：

```bash
cp .env.example .env
```

根据本地环境填写 `.env` 中的数据库配置和 Nacos 安全配置，包括管理员密码、Token 和 Server Identity。真实密钥只保存在本地 `.env` 文件中，不要提交到 Git 仓库。

### 2. 启动 Nacos

首先单独启动 Nacos：

```bash
docker compose up -d nacos
```

Nacos 控制台地址：

```text
http://localhost:18081
```

首次启动时，通过控制台完成管理员密码初始化。初始化完成后，再启动业务微服务。

Nacos 使用以下端口：

- 控制台：18081
- 服务端 HTTP：18848
- SDK gRPC：19848

### 3. 启动三个业务微服务

在仓库根目录执行：

```bash
docker compose up -d --build user-service task-service payment-service
```

查看容器状态：

```bash
docker compose ps
```

查看服务日志：

```bash
docker compose logs -f user-service task-service payment-service
```

按 `Ctrl + C` 可以退出日志查看，不会停止容器。

### 4. 查看 Nacos 服务注册情况

打开：

```text
http://localhost:18081
```

登录后进入服务列表，检查以下三个服务是否成功注册：

- `user-service`
- `task-service`
- `payment-service`

三个服务使用统一的服务分组 `CAMPUSRUNNER_GROUP`。正常情况下，每个服务应显示一个健康实例。

### 5. 跨服务调用验证

task-service 创建任务时，会通过 Nacos 服务发现获取 user-service 实例，并调用用户查询接口验证发单用户是否存在。

示例请求：

```bash
curl -i -X POST http://localhost:8082/api/tasks \
  -H "Content-Type: application/json" \
  -d '{
    "title": "Nacos服务发现验证",
    "description": "测试跨服务调用",
    "reward": 8,
    "publisherId": 1
  }'
```

预期结果：返回 HTTP 201，任务创建成功。

如果发单用户不存在，接口返回 HTTP 400；如果 user-service 没有可用实例，接口返回 HTTP 503。

### 6. 冒烟测试

在仓库根目录执行：

```bash
bash scripts/smoke-test.sh
```

脚本会检查 Nacos 控制台 HTTP 地址，以及三个业务微服务的 Actuator 健康检查接口。全部通过后显示：

```text
===== 所有检查通过！ =====
```

注意：冒烟测试只验证控制台和业务服务健康状态，不能代替跨服务业务调用测试。

### 7. 各微服务独立测试

三个服务均使用 H2 内存数据库进行持久化测试，业务单元测试通过 Mockito 模拟 Repository 或远程服务调用，不需要启动真实 MySQL 和 Nacos。

在仓库根目录分别执行：

**user-service**

```bash
bash monolith/mvnw -f services/user-service/pom.xml test
```

**task-service**

```bash
bash monolith/mvnw -f services/task-service/pom.xml test
```

**payment-service**

```bash
bash monolith/mvnw -f services/payment-service/pom.xml test
```

测试通过时，Maven 应输出 `BUILD SUCCESS`。

### 8. 停止微服务与 Nacos

停止并移除容器：

```bash
docker compose down
```

该命令不会删除命名数据卷。若需要清除持久化数据，才使用 `docker compose down -v`，请谨慎操作。