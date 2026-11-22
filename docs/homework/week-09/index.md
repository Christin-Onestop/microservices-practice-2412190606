# Week 09：API 网关与认证授权

## 1. API Gateway

### 1.1 实现内容

本周首先新增独立的 `gateway-service` 工程，作为 CampusRunner 微服务系统的统一访问入口。

主要完成以下工作：

- 新增 `services/gateway-service/` 工程，使用 Spring Cloud Gateway。
- 配置 Nacos 服务发现，使网关能够发现用户、任务和支付服务。
- 配置三条网关路由，使用服务名进行转发：
  - `/api/users/**` → `lb://user-service`
  - `/api/tasks/**` → `lb://task-service`
  - `/api/payments/**` → `lb://payment-service`
- 暴露 `/actuator/health` 健康检查接口。
- 在根目录 `compose.yaml` 中新增 Gateway 服务，容器端口为 8080，宿主机通过 8080 端口访问。
- 将原单体应用的宿主机端口调整为 18080，避免端口冲突。

### 1.2 配置与实现文件

- `services/gateway-service/pom.xml`
- `services/gateway-service/src/main/java/com/zjgsu/tyt/gateway/GatewayApplication.java`
- `services/gateway-service/src/main/resources/application.yml`
- `services/gateway-service/Dockerfile`
- `compose.yaml`

### 1.3 测试与验证

1. 执行 `docker compose build gateway-service`，Gateway 镜像构建成功。
2. 执行 `docker compose up -d gateway-service`，Gateway 容器启动成功，状态为 `healthy`。
3. 访问 `http://localhost:8080/actuator/health`，返回 HTTP 200，健康状态为 `UP`，Nacos 服务发现正常。
4. 通过网关访问三个真实业务接口，测试结果如下：
   - `GET /api/users/1`：返回 HTTP 200，成功获取用户信息。
   - `GET /api/tasks`：返回 HTTP 200，成功获取任务列表，共返回 17 条任务。
   - `GET /api/payments`：返回 HTTP 200，成功获取支付列表，当前返回空数组 `[]`。
5. 以上结果证明 Gateway 已能够通过 Nacos 服务发现，将用户、任务和支付请求转发至对应的下游微服务。

### 1.4 本节完成情况

已完成独立 API Gateway 工程创建、Nacos 服务发现、三条服务路由配置、Docker Compose 集成及健康检查。三条路由的请求转发已通过下游服务日志进行初步验证。


## 2. 认证服务

### 2.1 实现内容

本节在现有 user-service 中增加用户认证功能，实现基于用户名和密码的登录，并使用 JWT 作为身份认证凭证。

主要完成以下工作：

- 扩展 User 实体，增加 passwordHash 字段，用于保存密码哈希。
- 使用 BCryptPasswordEncoder 对用户密码进行加密存储，不在代码和数据库中保存明文密码。
- 扩展 UserRepository，增加根据用户名查询用户的方法。
- 新增登录请求和响应 DTO，规范登录接口的数据格式。
- 新增 JwtService，负责 JWT 的生成和解析，Token 默认有效期为 3600 秒。
- 新增 AuthService，实现用户名和密码校验，验证成功后签发 JWT。
- 新增 AuthController，提供 POST /api/auth/login 登录接口。
- 新增 DemoUserInitializer，初始化普通学生和管理员两个演示账号。
- 通过环境变量配置 JWT 密钥和演示账号密码，避免将敏感信息写入源代码。
- 在 Gateway 中增加 /api/auth/** 路由，将认证请求转发至 user-service。

演示账号：

| 用户名 | 角色 |
|---|---|
| student01 | STUDENT |
| admin01 | ADMIN |

### 2.2 配置与实现文件

- services/user-service/pom.xml
- services/user-service/src/main/java/com/zjgsu/tyt/user/entity/User.java
- services/user-service/src/main/java/com/zjgsu/tyt/user/repository/UserRepository.java
- services/user-service/src/main/java/com/zjgsu/tyt/user/config/PasswordConfig.java
- services/user-service/src/main/java/com/zjgsu/tyt/user/config/DemoUserInitializer.java
- services/user-service/src/main/java/com/zjgsu/tyt/user/config/SecurityConfig.java
- services/user-service/src/main/java/com/zjgsu/tyt/user/dto/LoginRequest.java
- services/user-service/src/main/java/com/zjgsu/tyt/user/dto/LoginResponse.java
- services/user-service/src/main/java/com/zjgsu/tyt/user/security/JwtService.java
- services/user-service/src/main/java/com/zjgsu/tyt/user/service/AuthService.java
- services/user-service/src/main/java/com/zjgsu/tyt/user/controller/AuthController.java
- services/user-service/src/main/resources/application.yml
- services/user-service/Dockerfile
- services/gateway-service/src/main/resources/application.yml
- compose.yaml
- .env

### 2.3 测试与验证

1. 执行 Maven 编译和打包，结果为 BUILD SUCCESS。
2. 重新构建并启动两个 user-service 实例，两个容器均通过健康检查，状态为 healthy。
3. 查询 MySQL users 表，确认 student01 和 admin01 两个账号均已成功初始化，password_hash 字段不为空。
4. 通过 Gateway 测试学生账号登录，返回 HTTP 200，成功获得 JWT，用户名为 student01，角色为 STUDENT。
5. 测试管理员账号登录，返回 HTTP 200，成功获得 JWT，用户名为 admin01，角色为 ADMIN。
6. 使用错误密码登录，返回 HTTP 401 Unauthorized，用户名和密码校验失败。
7. 以上结果证明用户认证接口、密码哈希存储和 JWT 签发功能正常。

### 2.4 本节完成情况

已完成用户认证功能开发，实现 BCrypt 密码哈希存储、JWT 签发、学生和管理员两种角色的演示账号初始化，并通过 Gateway 成功访问登录接口。学生登录、管理员登录和错误密码验证均已通过。

本节主要完成身份认证和 Token 签发，JWT 的网关验证、角色授权以及下游服务访问保护将在下一节继续实现。

## 3. 网关鉴权

### 3.1 实现内容

本节在 API Gateway 中增加 JWT 鉴权和角色权限控制。

主要完成以下工作：

- 在 Gateway 中增加 JWT 校验逻辑，验证 Token 签名和有效期。
- 登录接口 `POST /api/auth/login` 无需携带 Token。
- 其他 `/api/**` 业务接口必须携带有效的 Bearer Token。
- 未携带 Token 或 Token 无效时，返回 HTTP 401。
- 增加管理员接口 `GET /api/admin/users`，仅允许 ADMIN 角色访问。
- STUDENT 访问管理员接口时返回 HTTP 403。
- 清理客户端传入的身份请求头，避免通过伪造身份信息绕过权限校验。
- 移除用户、任务和支付服务的宿主机端口映射，使 Gateway 成为外部访问业务服务的统一入口。

### 3.2 配置与实现文件

主要新增或修改的文件：

- `services/gateway-service/src/main/java/com/zjgsu/tyt/gateway/security/JwtService.java`：负责 JWT 解析和签名校验。
- `services/gateway-service/src/main/java/com/zjgsu/tyt/gateway/security/JwtAuthenticationFilter.java`：负责请求拦截、身份校验和角色判断。
- `services/user-service/src/main/java/com/zjgsu/tyt/user/controller/AdminController.java`：提供管理员用户查询接口。
- `services/gateway-service/src/main/resources/application.yml`：配置 JWT 密钥和管理员接口路由。
- `compose.yaml`：配置 Gateway 的 JWT 环境变量，并取消业务服务的宿主机端口映射。
- `docs/security.md`：记录系统认证流程、角色权限和安全设计。

### 3.3 测试与验证

本节通过 curl 对网关鉴权进行验证。

已完成的验证包括：

- 未携带 Token 访问任务接口，返回 HTTP 401。
- 学生登录成功，并携带 Token 访问普通任务接口，返回 HTTP 200。
- 未携带 Token、仅伪造管理员身份请求头访问管理接口，返回 HTTP 401。
- 学生 Token 携带伪造的 ADMIN 请求头访问管理接口，仍返回 HTTP 403。
- 使用无效 Token 访问任务接口，返回 HTTP 401。
- 检查后端端口映射，确认用户、任务和支付服务均未向宿主机发布端口。
- 通过宿主机直接访问 8081、18082、8082、8083 端口，均无法建立连接。

### 3.4 本节完成情况

完成 Gateway JWT 鉴权、角色权限控制和后端服务端口隔离。通过测试验证了未登录请求拦截、无效 Token 拦截、客户端身份请求头防伪造，以及后端服务不能通过宿主机端口直接访问等安全措施。


## 4. 测试脚本

### 4.1 实现内容

新增 `scripts/auth-test.sh`，将网关鉴权测试流程自动化，使用 Bash、curl 和 Python 完成接口调用及结果判断。

脚本主要包含以下测试：
- 未登录访问任务接口，验证返回 HTTP 401。
- 使用 STUDENT 账号登录，获取 JWT Token。
- 携带学生 Token 访问任务接口，验证返回 HTTP 200。
- 使用学生 Token 访问管理员接口，验证返回 HTTP 403。
- 使用 ADMIN 账号登录，携带管理员 Token 访问管理接口，验证返回 HTTP 200。

### 4.2 测试与验证

执行命令：

`./scripts/auth-test.sh`

测试结果：
- 未登录访问任务接口：HTTP 401，通过。
- 学生登录：HTTP 200，通过。
- 学生访问任务接口：HTTP 200，通过。
- 学生访问管理员接口：HTTP 403，通过。
- 管理员登录：HTTP 200，通过。
- 管理员访问管理接口：HTTP 200，通过。

本次自动化测试共执行 6 项，全部通过，失败 0 项。

### 4.3 本节完成情况

完成网关鉴权自动化测试脚本，实现登录认证、Token 校验和角色权限测试的自动执行，便于后续重复验证系统安全功能。
