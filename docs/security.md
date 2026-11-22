# CampusRunner 安全设计

## 1. 认证机制

系统采用 JWT（JSON Web Token）实现用户身份认证。

用户通过 `POST /api/auth/login` 提交用户名和密码。认证服务使用 BCrypt 校验密码，验证成功后签发 JWT。

JWT 包含以下信息：
- `sub`：用户名
- `role`：用户角色
- `iat`：签发时间
- `exp`：过期时间

当前 Token 有效期为 3600 秒，使用统一配置的密钥进行 HMAC 签名。Gateway 和用户服务使用相同的 JWT 密钥。

## 2. 网关鉴权流程

1. 客户端通过 Gateway 发起 HTTP 请求。
2. 登录请求 `POST /api/auth/login` 不需要携带 Token。
3. 其他 `/api/**` 业务请求必须携带 `Authorization: Bearer <token>`。
4. Gateway 校验 JWT 签名、有效期、用户名和角色信息。
5. 校验失败返回 HTTP 401。
6. 校验成功后，根据角色判断是否具有接口访问权限。
7. 通过校验的请求由 Gateway 转发到对应业务服务。

## 3. 角色权限

| 角色 | 权限 |
|---|---|
| STUDENT | 登录并访问普通业务接口 |
| ADMIN | 登录、访问普通业务接口及管理员接口 |

管理员接口：
- `GET /api/admin/users`

权限规则：
- 未携带 Token 或 Token 无效：返回 HTTP 401。
- STUDENT 访问管理员接口：返回 HTTP 403。
- ADMIN 访问管理员接口：允许访问。

## 4. Gateway 路由配置

| 路由路径 | 目标服务 | 说明 |
|---|---|---|
| `/api/auth/**` | user-service | 用户认证 |
| `/api/users/**` | user-service | 用户管理 |
| `/api/tasks/**` | task-service | 跑腿任务 |
| `/api/payments/**` | payment-service | 支付业务 |
| `/api/admin/**` | user-service | 管理员接口 |

所有业务请求统一经过 Gateway 的 8080 端口。

## 5. 身份请求头防伪造

Gateway 会先清理客户端传入的身份相关请求头，包括：
- `X-User-Id`
- `X-Username`
- `X-User-Role`
- `X-Gateway-User`
- `X-Gateway-Role`

JWT 校验成功后，Gateway 根据 Token 中的可信信息重新设置用户名和角色请求头，避免客户端通过伪造身份请求头提升权限。

## 6. 后端服务访问隔离

Docker Compose 中仅 Gateway 发布宿主机 8080 端口。

user-service、task-service、payment-service 均不发布宿主机端口，客户端不能通过宿主机端口直接访问业务服务，从而减少绕过 Gateway 的风险。

需要注意：未发布宿主机端口不等于容器网络内完全隔离。后续可进一步通过 Docker 网络划分和服务间认证增强内部访问安全。

## 7. 密钥与密码管理

- JWT 密钥通过 `.env` 配置，不写入代码仓库。
- `.env` 文件应加入 `.gitignore`。
- 用户密码使用 BCrypt 哈希存储，不以明文保存。
- JWT 密钥应保持足够随机，并由 Gateway 和用户服务统一使用。
- 不在日志、截图或文档中公开密码、JWT 密钥和完整 Token。
