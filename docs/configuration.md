# CampusRunner 多环境配置说明

## 1. 环境划分

项目使用 Nacos Config 管理非敏感配置，支持开发环境和测试环境。

| 环境 | Spring Profile | Nacos Group | 用途 |
|---|---|---|---|
| dev | dev | CAMPUSRUNNER_DEV | 本地开发与日常调试 |
| test | test | CAMPUSRUNNER_TEST | 自动化测试与演示 |

## 2. Nacos Data ID

每个微服务在不同环境下使用独立的 Data ID。

| 服务 | dev Data ID | test Data ID |
|---|---|---|
| user-service | user-service-dev.yaml | user-service-test.yaml |
| task-service | task-service-dev.yaml | task-service-test.yaml |
| payment-service | payment-service-dev.yaml | payment-service-test.yaml |
| gateway-service | gateway-service-dev.yaml | gateway-service-test.yaml |

所有 Data ID 均使用 YAML 格式。

## 3. 配置内容

Nacos 中存放日志级别、配置来源和版本标识等非敏感配置。

- dev 环境：日志级别 DEBUG，配置来源 nacos-dev。
- test 环境：日志级别 INFO，配置来源 nacos-test。

数据库密码、JWT 密钥等敏感信息不存放在 Nacos 配置中，仍通过环境变量管理。

## 4. 环境切换

项目通过以下环境变量控制运行环境：

- SPRING_PROFILES_ACTIVE：指定 Spring Profile。
- CAMPUSRUNNER_CONFIG_GROUP：指定 Nacos Config Group。

切换到 dev 环境：

```bash
SPRING_PROFILES_ACTIVE=dev CAMPUSRUNNER_CONFIG_GROUP=CAMPUSRUNNER_DEV \
docker compose up -d --force-recreate \
user-service user-service-2 task-service payment-service gateway-service
```