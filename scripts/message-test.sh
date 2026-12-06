#!/usr/bin/env bash
set -euo pipefail

BASE_URL="${BASE_URL:-http://localhost:8080}"
TMP_DIR=$(mktemp -d)
trap 'rm -rf "$TMP_DIR"' EXIT

if [[ -f .env ]]; then
  set -a
  source .env
  set +a
fi

: "${AUTH_DEMO_STUDENT_PASSWORD:?缺少学生测试密码}"
: "${AUTH_DEMO_ADMIN_PASSWORD:?缺少管理员测试密码}"

PASS=0
FAIL=0

check_status() {
  local name="$1"
  local expected="$2"
  local actual="$3"

  if [[ "$actual" == "$expected" ]]; then
    echo "[PASS] $name"
    PASS=$((PASS + 1))
  else
    echo "[FAIL] $name：预期 $expected，实际 $actual"
    FAIL=$((FAIL + 1))
  fi
}

login() {
  local username="$1"
  local password="$2"
  local output="$3"

  python3 -c '
import json, sys
print(json.dumps({"username": sys.argv[1], "password": sys.argv[2]}))
' "$username" "$password" |
    curl -sS -X POST "$BASE_URL/api/auth/login" \
      -H "Content-Type: application/json" \
      --data-binary @- \
      -o "$output" \
      -w '%{http_code}'
}

get_value() {
  python3 -c '
import json, sys
data = json.load(open(sys.argv[1]))
value = data
for key in sys.argv[2:]:
    value = value[key]
print(value)
' "$@"
}

echo "========== CampusRunner RabbitMQ 消息测试 =========="

# 1. 管理员登录
status=$(login admin01 "$AUTH_DEMO_ADMIN_PASSWORD" "$TMP_DIR/admin.json")
check_status "管理员登录" "200" "$status"
[[ "$status" == "200" ]] || exit 1

ADMIN_TOKEN=$(get_value "$TMP_DIR/admin.json" token)

# 2. 获取学生 ID
status=$(curl -sS -o "$TMP_DIR/users.json" -w '%{http_code}' \
  -H "Authorization: Bearer $ADMIN_TOKEN" \
  "$BASE_URL/api/admin/users")

check_status "获取用户列表" "200" "$status"
[[ "$status" == "200" ]] || exit 1

STUDENT_ID=$(python3 -c '
import json, sys
users = json.load(open(sys.argv[1]))
matches = [u["id"] for u in users if u["username"] == "student01"]
if len(matches) != 1:
    raise SystemExit("无法唯一确定 student01 的 ID")
print(matches[0])
' "$TMP_DIR/users.json")

echo "学生用户 ID：$STUDENT_ID"

# 3. 学生登录
status=$(login student01 "$AUTH_DEMO_STUDENT_PASSWORD" "$TMP_DIR/student.json")
check_status "学生登录" "200" "$status"
[[ "$status" == "200" ]] || exit 1

STUDENT_TOKEN=$(get_value "$TMP_DIR/student.json" token)

# 4. 发布任务
python3 -c '
import json, sys
print(json.dumps({
    "title": "RabbitMQ消息测试任务",
    "description": "用于验证TaskPublished领域事件",
    "reward": 5.00,
    "publisherId": int(sys.argv[1])
}, ensure_ascii=False))
' "$STUDENT_ID" > "$TMP_DIR/task.json"

status=$(curl -sS -X POST "$BASE_URL/api/tasks" \
  -H "Authorization: Bearer $STUDENT_TOKEN" \
  -H "Content-Type: application/json" \
  --data-binary @"$TMP_DIR/task.json" \
  -o "$TMP_DIR/created-task.json" \
  -w '%{http_code}')

check_status "发布跑腿任务" "201" "$status"
[[ "$status" == "201" ]] || {
  cat "$TMP_DIR/created-task.json"
  exit 1
}

TASK_ID=$(get_value "$TMP_DIR/created-task.json" id)
echo "成功创建任务 ID：$TASK_ID"

# 5. 等待消费者处理消息
echo "等待 user-service 消费消息..."

CONSUMED=false

for i in $(seq 1 30); do
  if docker compose logs --since=3m user-service user-service-2 2>&1 |
      grep -Fq "taskId=$TASK_ID"; then
    CONSUMED=true
    break
  fi
  sleep 1
done

if [[ "$CONSUMED" == "true" ]]; then
  echo "[PASS] user-service 已消费 TaskPublished 事件"
  PASS=$((PASS + 1))
else
  echo "[FAIL] 等待超时，未在消费者日志中找到任务 ID：$TASK_ID"
  FAIL=$((FAIL + 1))
  echo "请检查消费者日志："
  docker compose logs --tail=50 user-service user-service-2
fi

echo "=================================================="
echo "测试通过：$PASS 项，测试失败：$FAIL 项"

[[ "$FAIL" -eq 0 ]] || exit 1
echo "RabbitMQ 端到端消息测试通过！"
