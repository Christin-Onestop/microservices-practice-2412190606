#!/usr/bin/env bash
set -euo pipefail

BASE_URL="${BASE_URL:-http://localhost:8080}"
TMP_DIR=$(mktemp -d)
trap 'rm -rf "$TMP_DIR"' EXIT

# 读取本地环境变量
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
    echo "[PASS] $name：HTTP $actual"
    PASS=$((PASS + 1))
  else
    echo "[FAIL] $name：预期 HTTP $expected，实际 HTTP $actual"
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

get_token() {
  python3 -c '
import json, sys
print(json.load(open(sys.argv[1]))["token"])
' "$1"
}

echo "========== CampusRunner 网关鉴权测试 =========="

# 1. 未登录访问受保护接口
status=$(curl -sS -o /dev/null -w '%{http_code}' \
  "$BASE_URL/api/tasks" || true)
check_status "未登录访问任务接口" "401" "$status"

# 2. 学生登录获取 Token
status=$(login "student01" "$AUTH_DEMO_STUDENT_PASSWORD" \
  "$TMP_DIR/student.json")
check_status "学生登录" "200" "$status"

if [[ "$status" != "200" ]]; then
  echo "学生登录失败，无法继续学生权限测试。"
  exit 1
fi

STUDENT_TOKEN=$(get_token "$TMP_DIR/student.json")

# 3. 携带 Token 访问普通业务接口
status=$(curl -sS -o /dev/null -w '%{http_code}' \
  -H "Authorization: Bearer $STUDENT_TOKEN" \
  "$BASE_URL/api/tasks" || true)
check_status "学生访问任务接口" "200" "$status"

# 4. 低权限用户访问管理员接口
status=$(curl -sS -o /dev/null -w '%{http_code}' \
  -H "Authorization: Bearer $STUDENT_TOKEN" \
  "$BASE_URL/api/admin/users" || true)
check_status "学生访问管理员接口" "403" "$status"

# 5. 管理员登录并访问管理员接口
status=$(login "admin01" "$AUTH_DEMO_ADMIN_PASSWORD" \
  "$TMP_DIR/admin.json")
check_status "管理员登录" "200" "$status"

if [[ "$status" == "200" ]]; then
  ADMIN_TOKEN=$(get_token "$TMP_DIR/admin.json")
  status=$(curl -sS -o /dev/null -w '%{http_code}' \
    -H "Authorization: Bearer $ADMIN_TOKEN" \
    "$BASE_URL/api/admin/users" || true)
  check_status "管理员访问管理接口" "200" "$status"
fi

echo "=============================================="
echo "测试通过：$PASS 项，测试失败：$FAIL 项"

if [[ "$FAIL" -gt 0 ]]; then
  exit 1
fi

echo "所有鉴权测试均已通过。"
