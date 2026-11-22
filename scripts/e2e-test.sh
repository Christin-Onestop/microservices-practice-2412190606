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

db_count() {
    docker exec campusrunner-task-db sh -c \
    'mysql -u"$MYSQL_USER" -p"$MYSQL_PASSWORD" "$MYSQL_DATABASE" -Nse "SELECT COUNT(*) FROM tasks;"' \
    2>/dev/null
}

check_error_json() {
    local expected_status="$1"

    python3 - "$BODY_FILE" "$expected_status" <<'PY'
import json
import sys

path, expected = sys.argv[1], int(sys.argv[2])

with open(path, encoding="utf-8") as f:
    data = json.load(f)

if not isinstance(data, dict):
    raise SystemExit("错误响应不是 JSON 对象")

if "status" in data and data["status"] != expected:
    raise SystemExit(f"JSON 状态码错误：{data['status']}")

if not any(key in data for key in ("detail", "error", "message", "title")):
    raise SystemExit("错误响应缺少错误描述")

print("错误 JSON 格式及状态信息正确")
PY
}

echo "========== CampusRunner E2E 测试 =========="

command -v python3 >/dev/null || fail "未安装 Python3"

curl -fsS http://localhost:8082/actuator/health >/dev/null \
    || fail "task-service 未正常运行"

curl -fsS http://localhost:8081/actuator/health >/dev/null \
    || fail "user-service 未正常运行"

curl -fsS http://localhost:18082/actuator/health >/dev/null \
    || fail "user-service-2 未正常运行"

pass "三个服务健康检查通过"

# 测试一：正常用户创建任务
BEFORE=$(db_count)

STATUS=$(request 1 "E2E正常用户测试")

[[ "$STATUS" == "201" ]] \
    || fail "正常用户测试失败，HTTP $STATUS：$(cat "$BODY_FILE")"

python3 - "$BODY_FILE" <<'PY'
import json
import sys
from decimal import Decimal

with open(sys.argv[1], encoding="utf-8") as f:
    task = json.load(f, parse_float=Decimal)

assert isinstance(task.get("id"), int) and task["id"] > 0, "任务 ID 不正确"
assert task.get("title") == "E2E正常用户测试", "任务标题不正确"
assert Decimal(str(task.get("reward"))) == Decimal("8"), "任务赏金不正确"
assert task.get("publisherId") == 1, "发布者 ID 不正确"
assert task.get("status") == "OPEN", "任务状态不正确"

print("任务响应 JSON 字段验证通过")
PY

AFTER=$(db_count)

[[ "$AFTER" -eq $((BEFORE + 1)) ]] \
    || fail "正常创建后数据库记录数异常：$BEFORE -> $AFTER"

pass "正常创建任务，HTTP 201，JSON 正确，数据库新增 1 条"

# 测试二：不存在的用户
BEFORE=$(db_count)

STATUS=$(request 999999 "E2E不存在用户测试")

[[ "$STATUS" == "404" ]] \
    || fail "不存在用户测试失败，预期 404，实际 HTTP $STATUS：$(cat "$BODY_FILE")"

check_error_json 404 \
    || fail "不存在用户的错误 JSON 验证失败"

AFTER=$(db_count)

[[ "$AFTER" -eq "$BEFORE" ]] \
    || fail "不存在用户请求导致数据库记录变化：$BEFORE -> $AFTER"

pass "不存在用户返回 HTTP 404，错误 JSON 正确，数据库无新增"

# 测试三：模拟用户服务不可用
echo
echo "停止两个 user-service 实例，模拟依赖服务不可用..."

BEFORE=$(db_count)

docker compose stop user-service user-service-2

sleep 20

STATUS=$(request 1 "E2E服务不可用测试")

[[ "$STATUS" == "503" ]] \
    || fail "服务不可用测试失败，预期 503，实际 HTTP $STATUS：$(cat "$BODY_FILE")"

check_error_json 503 \
    || fail "服务不可用的错误 JSON 验证失败"

AFTER=$(db_count)

[[ "$AFTER" -eq "$BEFORE" ]] \
    || fail "服务不可用请求导致数据库记录变化：$BEFORE -> $AFTER"

pass "用户服务不可用返回 HTTP 503，错误 JSON 正确，数据库无新增"

# 测试四：恢复用户服务并验证业务调用
echo
echo "恢复两个 user-service 实例..."

docker compose start user-service user-service-2

# 等待两个实例健康检查通过，最多等待 90 秒
for i in $(seq 1 18); do
    if curl -fsS http://localhost:8081/actuator/health >/dev/null \
       && curl -fsS http://localhost:18082/actuator/health >/dev/null; then
        break
    fi

    if [[ "$i" -eq 18 ]]; then
        fail "用户服务恢复失败，健康检查未通过"
    fi

    sleep 5
done

pass "两个 user-service 实例健康检查通过"

# 等待 Nacos 更新服务实例状态
sleep 15

BEFORE=$(db_count)

STATUS=$(request 1 "E2E恢复后测试")

[[ "$STATUS" == "201" ]] \
    || fail "服务恢复后创建任务失败，HTTP $STATUS：$(cat "$BODY_FILE")"

python3 - "$BODY_FILE" <<'PY'
import json
import sys

with open(sys.argv[1], encoding="utf-8") as f:
    task = json.load(f)

assert isinstance(task.get("id"), int) and task["id"] > 0
assert task.get("title") == "E2E恢复后测试"
assert task.get("publisherId") == 1
assert task.get("status") == "OPEN"

print("恢复后任务响应 JSON 验证通过")
PY

AFTER=$(db_count)

[[ "$AFTER" -eq $((BEFORE + 1)) ]] \
    || fail "恢复后数据库记录数异常：$BEFORE -> $AFTER"

pass "服务恢复后创建任务成功，HTTP 201，JSON 正确，数据库新增 1 条"

echo
echo "========== E2E 测试全部通过 =========="
