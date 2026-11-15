# CampusRunner 跨服务通信设计

## 1. 业务场景

本项目选择“创建跑腿任务时验证任务发布者身份”作为跨服务业务流程。

学生发布跑腿任务时，task-service 不能只根据请求中的 publisherId 保存任务，还需要调用 user-service 查询该用户是否真实存在。只有用户存在，任务才能创建成功；如果用户不存在或用户服务不可用，则拒绝创建任务。

## 2. 服务调用关系

- 调用方：task-service
- 被调用方：user-service
- 调用方式：OpenFeign + Nacos 服务发现
- 被调用接口：`GET /api/users/{id}`
- 业务入口：`POST /api/tasks`

## 3. 调用链路

```mermaid
flowchart TD
    A[客户端提交创建任务请求] --> B[task-service]
    B --> C[OpenFeign UserServiceClient]
    C --> D[Nacos 服务发现]
    D --> E[user-service 实例]
    E --> F[查询用户信息]
    F --> G{用户是否存在}
    G -->|存在| H[task-service 保存任务]
    G -->|不存在| I[返回 HTTP 400]
    D -->|无可用实例| J[返回 HTTP 503]
    H --> K[返回 HTTP 201 和任务 JSON]
```

## 4. 业务规则

1. 创建任务前必须验证发布者是否存在。
2. 用户存在时，继续执行任务创建。
3. 用户不存在时，返回明确的业务错误，不保存任务。
4. user-service 不可用时，返回服务不可用错误，不得跳过验证。
5. 调用通过服务名 `user-service` 完成，不使用固定容器 IP。

## 5. 预期结果

通过 OpenFeign 实现服务间同步调用，并借助 Nacos 和负载均衡机制访问 user-service 的多个实例。后续通过请求日志和端到端测试验证调用成功、失败处理以及多实例分发情况。