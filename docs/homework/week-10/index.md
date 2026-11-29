## 1. 配置中心

### 实现内容

引入 Spring Cloud Alibaba Nacos Config 依赖，为 user-service、task-service、payment-service 和 gateway-service 配置 Nacos 配置中心接入。

开发环境使用 `CAMPUSRUNNER_DEV` 配置分组，分别创建以下 Data ID：

| 服务 | Data ID | Group |
|---|---|---|
| user-service | user-service-dev.yaml | CAMPUSRUNNER_DEV |
| task-service | task-service-dev.yaml | CAMPUSRUNNER_DEV |
| payment-service | payment-service-dev.yaml | CAMPUSRUNNER_DEV |
| gateway-service | gateway-service-dev.yaml | CAMPUSRUNNER_DEV |

配置中心存放非敏感配置，包括日志级别、配置来源和版本标识。数据库密码、JWT 密钥等敏感信息仍通过环境变量管理。

### 动态配置验证

新增 `CampusRunnerConfigInfoContributor`，通过 `/actuator/info` 查看服务读取到的配置来源和版本。

四个服务均成功读取 `source=nacos-dev`、`revision=dev-001`。随后将 user-service 的 Nacos 配置版本修改为 `dev-002`，无需重新打包或重启服务，即可读取到新版本，证明动态配置刷新生效。

### 自动化验证

运行：

```bash
./scripts/config-test.sh
```

## 2. 多环境配置

### 实现内容

项目支持开发环境 dev 和测试环境 test，通过 `SPRING_PROFILES_ACTIVE` 指定 Spring Profile，通过 `CAMPUSRUNNER_CONFIG_GROUP` 指定 Nacos Config Group。

| 环境 | Profile | Nacos Group |
|---|---|---|
| dev | dev | CAMPUSRUNNER_DEV |
| test | test | CAMPUSRUNNER_TEST |

四个微服务分别创建了 dev 和 test 两套 Nacos 配置，每套环境包含 user-service、task-service、payment-service 和 gateway-service 对应的独立 Data ID。

### 环境切换与验证

通过 Docker Compose 环境变量切换运行环境，无需修改业务代码。项目中的 `scripts/config-test.sh` 支持传入 `dev` 或 `test` 参数，自动检查五个应用实例（包含 user-service-2）读取的配置来源和版本。

测试结果：
- dev 环境：5 PASS / 0 FAIL。
- test 环境：5 PASS / 0 FAIL。

详细配置说明见 `docs/configuration.md`。

## 3. 动态配置验证

### 实现思路

在 user-service 中扩展 `CampusRunnerConfigInfoContributor`，通过 Spring Environment 动态读取 Nacos 配置，并通过 `/actuator/info` 暴露配置状态。

新增业务开关 `campusrunner.config.maintenance-mode`，用于模拟系统维护模式：
- `false`：正常运行。
- `true`：维护模式开启。

在 Nacos 的 `user-service-dev.yaml` 中配置该开关，并通过 `CAMPUSRUNNER_DEV` 分组进行管理。

### 动态刷新验证

首先将 `maintenance-mode` 设置为 `false`，重新构建并启动 user-service 和 user-service-2，使新增的配置读取代码生效。

随后在 Nacos 控制台将配置修改为 `true` 并发布。没有重新打包或重启服务，再次访问两个实例的 `/actuator/info`，均成功读取到：

- `source=nacos-dev`
- `revision=dev-002`
- `maintenanceMode=true`

证明 Nacos 配置变更能够动态刷新到正在运行的服务实例。

### 自动化验证

扩展 `scripts/config-test.sh`，支持检查环境配置、配置版本以及 user-service 的维护模式开关状态。

运行命令：

```bash
./scripts/config-test.sh dev true
```

## 4. 安全配置

### 实现思路

为避免将真实密码和密钥提交到 Git 仓库，项目采用环境变量管理敏感配置。

主要完成以下工作：

- 提供 `.env.example` 作为环境变量模板，包含项目运行所需的 28 个 Compose 环境变量。
- 将数据库密码、Nacos 认证凭据、JWT 密钥和演示账号密码设置为占位值。
- 保留本地 `.env` 文件存储实际配置，并通过 `.gitignore` 忽略该文件。
- 在 README.md 中补充环境变量的用途、配置方法和启动步骤。
- 支持通过 `SPRING_PROFILES_ACTIVE` 和 `CAMPUSRUNNER_CONFIG_GROUP` 切换运行环境及 Nacos 配置分组。

### 运行与检查命令

首次配置：

```bash
cp .env.example .env
```