# Week 12：应用扩容与验证

## 1. 扩容方案

### 1.1 扩容对象与服务职责

本次选择 CampusRunner 项目的 `task-service` 作为扩容对象。

`task-service` 是校园跑腿服务平台中的任务业务服务，主要负责跑腿任务的创建、查询等操作。任务数据保存在 MySQL 数据库中，服务通过 Gateway 统一对外提供 API 接口。

### 1.2 请求入口、数据库与验证接口

| 项目 | 配置 |
|---|---|
| 扩容对象 | `task-service` |
| 服务端口 | 8082 |
| 请求入口 | Gateway，宿主机端口 8080 |
| 服务注册与发现 | Nacos |
| 数据库 | task-service 使用的 MySQL 数据库（task-db） |
| 查询接口 | `GET /api/tasks` |
| 单条查询接口 | `GET /api/tasks/{id}` |
| 创建接口 | `POST /api/tasks` |

其中，创建接口用于验证任务写入，查询接口用于验证任务读取。

### 1.3 实例部署规划

本次扩容实验分为三个主要阶段：

| 实验阶段 | task-service 实例数 | 部署方式 |
|---|---:|---|
| 单实例阶段 | 1 | 使用原有 task-service 实例 |
| 双实例阶段 | 2 | 保留原实例，通过 Docker Compose 增加一个实例 |
| 恢复单实例阶段 | 1 | 恢复原实例，并将服务缩容为一个实例 |

扩容命令：

```bash
docker compose up -d --scale task-service=2 --no-recreate task-service
```

恢复单实例命令：

```bash
docker compose up -d --scale task-service=1 --no-recreate task-service
```

### 1.4 服务部署关系

Gateway、Nacos、task-service 实例和 MySQL 数据库之间的关系如下：

```text
                  客户端请求
                      |
                      v
               Gateway :8080
                      |
                      v
                    Nacos
                      |
              服务发现与实例选择
                 /         \
                v           v
       task-service-1   task-service-2
             :8082           :8082
                \             /
                 \           /
                  v         v
                   MySQL
                  task-db
```

Gateway 通过 Nacos 发现 task-service 的可用实例，并将请求转发给相应实例。两个 task-service 实例连接同一个 MySQL 数据库，共同访问任务数据。

### 1.5 共享数据与数据库连接影响

两个 task-service 实例需要访问同一份业务数据。如果每个实例分别使用独立数据库，就可能出现不同实例读取到的数据不一致的问题。

因此，本次实验让两个实例共享原有 MySQL 数据库，使一个实例创建的任务能够被另一个实例查询。

增加应用实例后，每个实例都可能建立自己的数据库连接池，因此数据库连接总数可能随实例数量增加。例如，两个实例的连接池配置相同时，数据库可能需要承受接近原来两倍的应用连接需求。

实际部署时，需要结合数据库最大连接数、连接池配置和数据库负载评估扩容规模，避免应用实例增加后数据库成为新的性能瓶颈。

## 2. 多实例配置

### 2.1 配置文件位置

本次多实例部署主要涉及以下配置文件：

- `compose.yaml`：定义 task-service 容器部署配置，移除固定的 `container_name`，允许 Compose 创建多个实例。
- `services/task-service/src/main/resources/application.yml`：配置 Nacos 服务注册发现和 MySQL 数据源。
- `services/gateway-service/src/main/resources/application.yml`：配置 Gateway 路由，通过服务发现访问 task-service。

### 2.2 关键配置

**Docker Compose**

task-service 不设置固定的 `container_name`，避免多个副本使用相同容器名称发生冲突。服务使用容器内部 8082 端口，不映射重复的宿主机端口。

**Nacos 服务注册**

两个实例使用相同的服务名称 `task-service` 和服务分组 `CAMPUSRUNNER_GROUP`，通过不同的容器 IP 区分实例。

**MySQL 数据库**

两个实例使用相同的数据库连接地址：

```text
jdbc:mysql://task-db:3306/campusrunner_task_db
```

两个实例共同访问同一份业务数据。

**Gateway 路由**

```yaml
- id: task-service
  uri: lb://task-service
  predicates:
    - Path=/api/tasks/**
```

其中 `lb://task-service` 表示 Gateway 通过服务发现和负载均衡选择可用实例。

### 2.3 扩容命令

将 task-service 扩容为两个实例：

```bash
docker compose up -d --scale task-service=2 --no-recreate task-service
```

查看实例运行状态：

```bash
docker compose ps task-service
```

检查两个实例的健康状态：

```bash
for id in $(docker compose ps -q task-service); do
  docker inspect -f \
  '{{.Name}} | {{.State.Status}} | {{if .State.Health}}{{.State.Health.Status}}{{else}}no-healthcheck{{end}}' \
  "$id"
done
```

### 2.4 配置验证结果

| 验证项目 | 验证结果 |
|---|---|
| Docker Compose 双实例运行 | PASS |
| 两个实例健康检查 | PASS |
| Nacos 同服务名双实例注册 | PASS |
| 实例 IP 地址能够区分 | PASS |
| 两个实例共享 MySQL 数据库 | PASS |
| Gateway 使用服务发现转发 | PASS |

Nacos 中两个实例的地址分别为：

- `172.18.0.11:8082`
- `172.18.0.12:8082`

两个实例均处于健康状态，满足多实例部署要求。
## 3. 扩容验证

### 3.1 自动化验证脚本

本次实验使用 `scripts/scaling-test.sh` 自动完成 task-service 的单实例基线验证、双实例扩容、停止原实例后的故障转移，以及恢复原实例后的缩容验证。

脚本主要检查以下内容：

- 通过 Gateway 创建任务，验证单实例写入。
- 扩容至两个实例，通过响应头 `X-Task-Service-Instance` 识别实际处理请求的实例。
- 停止原实例，验证剩余实例能够读取原有任务并创建新任务。
- 恢复原实例并缩容至一个实例，验证两条任务记录及关键字段仍然一致。
- 对服务发现切换期间的幂等 GET 查询进行有限重试，降低实例切换时短暂请求失败的影响。

运行命令：

```bash
chmod +x scripts/scaling-test.sh
./scripts/scaling-test.sh
```

### 3.2 单实例基线验证

实验批次：`20261213195750`

实验开始时，task-service 只有一个健康实例。

| 项目 | 实际结果 |
|---|---|
| 原实例名称 | `microservices-practice-2412190606-task-service-1` |
| 原实例 ID | `27c16d508781f2a94d44c7f09b2e6a62946a030766d02a463a32e8428e7deafe` |
| 原实例 IP | `172.18.0.12` |
| 基线任务 ID | `132` |
| 创建接口状态码 | HTTP 201 |
| 查询接口状态码 | HTTP 200 |

基线任务标题：

```text
W12-SCALING-20261213195750
```

任务创建后，通过 Gateway 查询任务，返回的 ID、标题、描述、奖励和发布者 ID 均与创建时一致。

验证结果：PASS。

### 3.3 双实例扩容与请求分配

扩容命令：

```bash
docker compose up -d --scale task-service=2 --no-recreate task-service
```

扩容后，两个实例均通过健康检查：

| 实例 | 容器名称 | 容器 IP |
|---|---|---|
| 原实例 | `microservices-practice-2412190606-task-service-1` | `172.18.0.12` |
| 新增实例 | `microservices-practice-2412190606-task-service-2` | `172.18.0.11` |

等待 45 秒，使 Nacos 和 Gateway 刷新服务实例列表。

随后通过 Gateway 连续发起任务查询请求，并读取响应头 `X-Task-Service-Instance`。

本次自动化脚本共发起 2 次有效查询：

| 实例 | 处理请求次数 |
|---|---:|
| 原实例 `172.18.0.12` | 1 |
| 新增实例 `172.18.0.11` | 1 |

两个实例均成功处理请求，说明 Gateway 能够通过服务发现将请求分配给不同实例。

验证结果：PASS。

### 3.4 停止原实例与故障转移

停止原实例：

```bash
docker stop 27c16d508781f2a94d44c7f09b2e6a62946a030766d02a463a32e8428e7deafe
```

停止后，task-service 剩余一个健康实例：

```text
172.18.0.11/c7cd6ddc4515
```

首先，通过 Gateway 查询原有基线任务：

- 任务 ID：`132`
- 查询结果：HTTP 200
- 任务关键字段：一致
- 实际处理实例：`172.18.0.11`

然后创建新的故障转移验证任务：

| 项目 | 实际结果 |
|---|---|
| 故障转移任务 ID | `133` |
| 标题 | `W12-FAILOVER-20261213195750` |
| 创建结果 | HTTP 201 |
| 查询结果 | HTTP 200 |
| 实际处理实例 | `172.18.0.11` |

说明停止原实例后，剩余实例仍能够正常读取原有业务数据，并完成新任务的创建和查询。

验证结果：PASS。

### 3.5 恢复原实例并缩容

重新启动原实例：

```bash
docker start 27c16d508781f2a94d44c7f09b2e6a62946a030766d02a463a32e8428e7deafe
```

等待原实例恢复健康后，将 task-service 缩容为一个实例：

```bash
docker compose up -d --scale task-service=1 --no-recreate task-service
```

最终保留实例：

| 项目 | 实际结果 |
|---|---|
| 容器名称 | `microservices-practice-2412190606-task-service-1` |
| 容器 ID | `27c16d508781f2a94d44c7f09b2e6a62946a030766d02a463a32e8428e7deafe` |
| 容器 IP | `172.18.0.12` |
| 实例数量 | 1 |
| 健康状态 | healthy |

缩容后，通过 Gateway 分别查询任务 `132` 和任务 `133`，两条记录均成功返回。

最终核对结果：

- 基线任务 ID、标题、描述、奖励和发布者 ID 一致。
- 故障转移任务 ID、标题、描述、奖励和发布者 ID 一致。
- 两条任务记录均未因实例停止、恢复或缩容而丢失。

验证结果：PASS。

### 3.6 自动化测试总结

本次 `scripts/scaling-test.sh` 执行结果：

| 验证阶段 | 验证内容 | 结果 |
|---|---|---|
| 阶段 1 | 单实例创建与查询基线任务 | PASS |
| 阶段 2 | 扩容至两个实例并验证请求分配 | PASS |
| 阶段 3 | 停止原实例后验证剩余实例读写 | PASS |
| 阶段 4 | 恢复原实例、缩容并验证数据一致性 | PASS |

四个阶段全部通过，证明 task-service 能够完成多实例扩容、实例故障后的业务接管，以及缩容后的数据一致性验证。

## 4. 复盘说明

### 4.1 新增实例读取扩容前数据的证据

本次实验中，单实例阶段由原实例创建了基线任务，任务 ID 为 `132`。

扩容至两个实例并停止原实例后，通过 Gateway 请求 `GET /api/tasks/132`，请求由新增实例 `172.18.0.11` 处理，返回 HTTP 200，且任务 ID、标题、描述、奖励和发布者 ID 均与原记录一致。

这说明新增实例能够读取扩容前的数据。其原因是两个 task-service 实例连接同一个 MySQL 数据库，共享同一份任务数据，而不是分别保存独立的数据副本。

### 4.2 停止一个应用实例后仍可继续服务的条件

停止原实例后，剩余的 task-service 实例仍然健康，并且能够通过 Gateway 正常处理请求。

要实现这种故障转移，需要满足以下条件：

- 至少有一个其他应用实例正常运行，并通过健康检查。
- 剩余实例已经完成启动，能够正常连接 MySQL 等必要依赖。
- 剩余实例已注册到 Nacos，服务发现能够识别可用实例。
- Gateway 能够获取更新后的实例列表，并将请求转发到健康实例。
- 多个应用实例共享正确的数据库和必要的业务配置。

因此，增加实例数量本身并不保证故障转移成功，还需要保证实例就绪、依赖可用以及服务发现和网关路由正常。

### 4.3 数据库瓶颈或不可用时的扩容局限

如果数据库已经成为性能瓶颈，仅增加 task-service 实例通常不能解决问题。

原因是多个应用实例仍然访问同一个数据库，增加实例可能进一步增加数据库连接数和查询压力，使数据库负载加重。如果数据库不可用，所有依赖该数据库的应用实例都可能无法正常完成任务读写。

因此，应用扩容需要结合数据库连接池、最大连接数、查询性能和数据库可用性进行评估。必要时还需要通过优化 SQL、增加缓存、读写分离或提升数据库资源等方式改善数据库层的性能和可用性。

### 4.4 实验中发现的问题与处理

第一次自动化验证时，停止原 task-service 实例后，Gateway 曾短暂尝试访问已经停止的旧实例 IP，导致任务查询返回 HTTP 500。Gateway 日志中出现 `NoRouteToHostException`。

检查后发现，这是实例停止期间服务发现和网关路由刷新存在时间差造成的现象，并非任务数据丢失或数据库连接故障。

针对该问题，本次调整了 `scripts/scaling-test.sh`：

- 将默认服务发现等待时间从 15 秒增加到 45 秒。
- 为幂等 GET 查询增加有限次数的重试。
- 在验证过程中检查响应头 `X-Task-Service-Instance`，确认实际处理请求的实例。

调整后重新执行自动化测试，四个阶段全部通过。停止原实例后的数据读取、新任务创建，以及恢复并缩容后的数据一致性检查均成功。

本次实验说明，多实例部署除了需要正确配置 Docker Compose、Nacos、Gateway 和共享数据库，还需要考虑服务发现更新期间的短暂状态变化。

