#!/usr/bin/env bash
set -Eeuo pipefail

BASE_URL="http://localhost:8082/api/tasks"
BODY_FILE=$(mktemp)

cleanup() {
    echo
    echo "正在恢复 user-service 实例..."
    docker compose start user-service user-service-2 >/dev/null || true
    rm -f "$BODY_FILE"
}

trap cleanup EXIT

pass() {
    echo "[PASS] $1"
}

fail() {
    echo "[FAIL] $1"
    exit 1
}

request() {
    local publisher_id="$1"
    local title="$2"

    curl -sS --max-time 15 \
        -o "$BODY_FILE" \
        -w "%{http_code}" \
        -X POST "$BASE_URL" \
        -H "Content-Type: application/json" \
        -d "{
            \"title\": \"$title\",
            \"description\": \"CampusRunner E2E 测试\",
            \"reward\": 8,
            \"publisherId\": $publisher_id
        }"
}

echo "========== CampusRunner E2E 测试 =========="

# 检查服务状态
curl -fsS http://localhost:8082/actuator/health >/dev/null \
    || fail "task-service 未正常运行"

curl -fsS http://localhost:8081/actuator/health >/dev/null \
    || fail "user-service 未正常运行"

curl -fsS http://localhost:18082/actuator/health >/dev/null \
    || fail "user-service-2 未正常运行"

pass "三个服务健康检查通过"

# 测试一：正常用户
STATUS=$(request 1 "E2E正常用户测试")
[[ "$STATUS" == "201" ]] \
    && pass "正常用户创建任务，HTTP 201" \
    || fail "正常用户测试失败，HTTP $STATUS：$(cat "$BODY_FILE")"

# 测试二：不存在的用户
STATUS=$(request 999999 "E2E不存在用户测试")
[[ "$STATUS" == "400" ]] \
    && pass "不存在的用户创建任务，HTTP 400" \
    || fail "不存在用户测试失败，HTTP $STATUS：$(cat "$BODY_FILE")"

# 测试三：模拟用户服务不可用
echo
echo "停止两个 user-service 实例，模拟依赖服务不可用..."
docker compose stop user-service user-service-2

# 等待 Nacos 更新实例状态
sleep 20

STATUS=$(request 1 "E2E服务不可用测试")

[[ "$STATUS" == "503" ]] \
    && pass "用户服务不可用时，任务创建返回 HTTP 503" \
    || fail "服务不可用测试结果异常，HTTP $STATUS：$(cat "$BODY_FILE")"

echo
echo "========== E2E 测试全部通过 =========="
