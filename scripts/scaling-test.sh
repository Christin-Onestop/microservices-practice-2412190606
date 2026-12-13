#!/usr/bin/env bash
set -Eeuo pipefail

# Week 12：task-service 四阶段扩容验证
BASE_URL="${BASE_URL:-http://localhost:8080}"
MAX_WAIT="${MAX_WAIT:-90}"
DISCOVERY_WAIT="${DISCOVERY_WAIT:-45}"
PROBE_LIMIT="${PROBE_LIMIT:-30}"

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT_DIR"

log() {
  echo
  echo "========== $* =========="
}

fail() {
  echo "FAIL: $*" >&2
  exit 1
}

command -v docker >/dev/null || fail "未找到 docker"
command -v curl >/dev/null || fail "未找到 curl"
command -v jq >/dev/null || fail "未找到 jq"
[[ -f .env ]] || fail "项目根目录缺少 .env 文件"

set -a
# shellcheck disable=SC1091
source .env
set +a
: "${AUTH_DEMO_STUDENT_PASSWORD:?请在 .env 中配置 AUTH_DEMO_STUDENT_PASSWORD}"

RUN_ID="$(date +%Y%m%d%H%M%S)"
BASE_TITLE="W12-SCALING-${RUN_ID}"
FAILOVER_TITLE="W12-FAILOVER-${RUN_ID}"
BASE_DESCRIPTION="Week 12 单实例基线记录，实验批次 ${RUN_ID}"
FAILOVER_DESCRIPTION="Week 12 原实例停止后的任务创建验证，实验批次 ${RUN_ID}"

TOKEN=""
BASELINE_ID=""
FAILOVER_ID=""
ORIGINAL_ID=""
ORIGINAL_NAME=""
ORIGINAL_IP=""
SECONDARY_ID=""
SECONDARY_NAME=""
SECONDARY_IP=""
LIFECYCLE_STARTED=0
SUCCESS=0

TMP_DIR="$(mktemp -d)"
trap 'rm -rf "$TMP_DIR"' EXIT

cleanup() {
  local status=$?
  if [[ "$SUCCESS" != "1" && "$LIFECYCLE_STARTED" == "1" ]]; then
    echo
    echo "检测到实验未正常完成，尝试恢复原实例并缩容至一个……"
    docker start "$ORIGINAL_ID" >/dev/null 2>&1 || true
    sleep 5
    docker compose up -d --scale task-service=1 --no-recreate task-service \
      >/dev/null 2>&1 || true
    echo "已尝试恢复，请检查：docker compose ps task-service"
  fi
  exit "$status"
}
trap cleanup EXIT

task_object() {
  jq -c 'if (.data? | type) == "object" then .data else . end'
}

container_status() {
  docker inspect -f \
    '{{if .State.Health}}{{.State.Health.Status}}{{else}}{{.State.Status}}{{end}}' \
    "$1" 2>/dev/null || true
}

container_ip() {
  docker inspect -f \
    '{{range .NetworkSettings.Networks}}{{.IPAddress}}{{end}}' "$1"
}

wait_healthy() {
  local container="$1"
  local elapsed=0
  local status=""

  while (( elapsed < MAX_WAIT )); do
    status="$(container_status "$container")"
    if [[ "$status" == "healthy" ]]; then
      echo "$container：healthy"
      return 0
    fi
    sleep 3
    elapsed=$((elapsed + 3))
  done

  docker logs --tail 40 "$container" 2>&1 || true
  fail "等待容器健康超时：$container，状态：${status:-unknown}"
}

wait_instance_count() {
  local expected="$1"
  local elapsed=0
  local -a ids=()

  while (( elapsed < MAX_WAIT )); do
    mapfile -t ids < <(docker compose ps -q task-service)

    if (( ${#ids[@]} == expected )); then
      local all_healthy=1
      local id
      for id in "${ids[@]}"; do
        [[ "$(container_status "$id")" == "healthy" ]] || all_healthy=0
      done

      if (( all_healthy == 1 )); then
        echo "task-service 实例数量：${#ids[@]}，全部 healthy"
        return 0
      fi
    fi

    sleep 3
    elapsed=$((elapsed + 3))
  done

  docker compose ps task-service
  fail "等待 ${expected} 个健康实例超时"
}

login() {
  local response
  response="$(curl -fsS -X POST "$BASE_URL/api/auth/login" \
    -H 'Content-Type: application/json' \
    -d "$(jq -nc --arg password "$AUTH_DEMO_STUDENT_PASSWORD" \
      '{username:"student01",password:$password}')")" \
    || fail "登录失败，请检查 Gateway 和演示账号"

  TOKEN="$(echo "$response" | jq -r '.token // .data.token // empty')"
  [[ -n "$TOKEN" ]] || fail "登录响应中没有 token"
}

# 读取响应头中的实例标识。
get_instance_header() {
  awk 'tolower($1) == "x-task-service-instance:" {
    gsub("\r", "", $2); print $2
  }' "$1" | tail -n 1
}

# GET 任务，并核对 ID、标题、描述、奖励、发布者。
# 第六个参数可选：要求响应来自指定容器 IP。
verify_task() {
  local id="$1"
  local expected_title="$2"
  local expected_description="$3"
  local expected_reward="$4"
  local expected_ip="${5:-}"
  local headers="$TMP_DIR/get-headers"
  local body="$TMP_DIR/get-body"
  local status object instance

  status="$(curl -sS -D "$headers" -o "$body" -w '%{http_code}' \
    "$BASE_URL/api/tasks/$id" \
    -H "Authorization: Bearer $TOKEN")" \
    || fail "查询任务 $id 时网络请求失败"

  [[ "$status" == "200" ]] || {
    cat "$body" >&2
    fail "任务 $id 查询返回 HTTP $status"
  }

  object="$(cat "$body" | task_object)"
  [[ "$(echo "$object" | jq -r '.id // empty')" == "$id" ]] \
    || fail "任务 $id 的 ID 不一致"
  [[ "$(echo "$object" | jq -r '.title // empty')" == "$expected_title" ]] \
    || fail "任务 $id 的 title 不一致"
  [[ "$(echo "$object" | jq -r '.description // empty')" == "$expected_description" ]] \
    || fail "任务 $id 的 description 不一致"
  jq -e --argjson reward "$expected_reward" \
    '.reward == $reward' <<<"$object" >/dev/null \
    || fail "任务 $id 的 reward 不一致"
  [[ "$(echo "$object" | jq -r '.publisherId // empty')" == "2" ]] \
    || fail "任务 $id 的 publisherId 不一致"

  instance="$(get_instance_header "$headers")"
  [[ -n "$instance" ]] || fail "任务 $id 响应缺少 X-Task-Service-Instance"

  if [[ -n "$expected_ip" && "$instance" != "$expected_ip/"* ]]; then
    fail "任务 $id 应由 $expected_ip 处理，实际为 $instance"
  fi

  echo "任务 $id：PASS（字段一致；实例：$instance）" >&2
  printf '%s' "$instance"
}

# Gateway 服务发现切换期间，对幂等 GET 查询进行有限重试。
verify_task_retry() {
  local elapsed=0
  local instance=""

  while (( elapsed < MAX_WAIT )); do
    if instance="$(verify_task "$@" 2>/dev/null)"; then
      echo "Gateway 查询成功（等待 ${elapsed}s；实例：$instance）" >&2
      printf '%s' "$instance"
      return 0
    fi

    sleep 3
    elapsed=$((elapsed + 3))
  done

  fail "Gateway 在 ${MAX_WAIT}s 内未能稳定读取任务 ${1}"
}

# 创建任务，验证 HTTP 状态并返回 ID。
create_task() {
  local title="$1"
  local description="$2"
  local reward="$3"
  local headers="$TMP_DIR/post-headers"
  local body="$TMP_DIR/post-body"
  local status object id

  status="$(curl -sS -D "$headers" -o "$body" -w '%{http_code}' \
    -X POST "$BASE_URL/api/tasks" \
    -H "Authorization: Bearer $TOKEN" \
    -H 'Content-Type: application/json' \
    -d "$(jq -nc \
      --arg title "$title" \
      --arg description "$description" \
      --argjson reward "$reward" \
      '{title:$title,description:$description,reward:$reward,publisherId:2}')")" \
    || fail "创建任务时网络请求失败：$title"

  [[ "$status" == "201" || "$status" == "200" ]] || {
    cat "$body" >&2
    fail "创建任务 $title 返回 HTTP $status"
  }

  object="$(cat "$body" | task_object)"
  id="$(echo "$object" | jq -r '.id // empty')"
  [[ "$id" =~ ^[0-9]+$ ]] || fail "创建任务响应中没有有效 ID：$title"

  echo "创建任务 $id：HTTP $status；实例：$(get_instance_header "$headers")" >&2
  printf '%s' "$id"
}

log "准备实验环境"

# 本脚本要求开始时只有一个健康实例，以便准确识别原实例。
mapfile -t INITIAL_IDS < <(docker compose ps -q task-service)
(( ${#INITIAL_IDS[@]} == 1 )) \
  || fail "开始实验前必须只有一个 task-service 实例；当前数量：${#INITIAL_IDS[@]}"

ORIGINAL_ID="${INITIAL_IDS[0]}"
ORIGINAL_NAME="$(docker inspect -f '{{.Name}}' "$ORIGINAL_ID" | sed 's#^/##')"

wait_healthy "$ORIGINAL_ID"
ORIGINAL_IP="$(container_ip "$ORIGINAL_ID")"
[[ -n "$ORIGINAL_IP" ]] || fail "无法获取原实例容器 IP"

echo "原实例名称：$ORIGINAL_NAME"
echo "原实例 ID：$ORIGINAL_ID"
echo "原实例 IP：$ORIGINAL_IP"

login

log "阶段 1：单实例基线"

BASELINE_ID="$(create_task "$BASE_TITLE" "$BASE_DESCRIPTION" 12.13)"
verify_task "$BASELINE_ID" "$BASE_TITLE" "$BASE_DESCRIPTION" 12.13 "$ORIGINAL_IP" >/dev/null

echo "基线任务 ID：$BASELINE_ID"
echo "基线标题：$BASE_TITLE"
echo "原容器 ID：$ORIGINAL_ID"
echo "阶段 1：PASS"

LIFECYCLE_STARTED=1

log "阶段 2：扩容至两个实例并验证 Gateway 请求分配"

# 保留当前原实例，只增加一个副本。
docker compose up -d --scale task-service=2 --no-recreate task-service
wait_instance_count 2

mapfile -t INSTANCE_IDS < <(docker compose ps -q task-service)
SECONDARY_ID=""
for id in "${INSTANCE_IDS[@]}"; do
  if [[ "$id" != "$ORIGINAL_ID" ]]; then
    SECONDARY_ID="$id"
    break
  fi
done
[[ -n "$SECONDARY_ID" ]] || fail "未找到新增实例"

SECONDARY_NAME="$(docker inspect -f '{{.Name}}' "$SECONDARY_ID" | sed 's#^/##')"
SECONDARY_IP="$(container_ip "$SECONDARY_ID")"
[[ -n "$SECONDARY_IP" ]] || fail "无法获取新增实例 IP"

echo "原实例：$ORIGINAL_NAME ($ORIGINAL_IP)"
echo "新增实例：$SECONDARY_NAME ($SECONDARY_IP)"
echo "等待 ${DISCOVERY_WAIT} 秒，让 Nacos 和 Gateway 刷新实例列表……"
sleep "$DISCOVERY_WAIT"

# 通过同一个 Gateway 重复查询基线记录。
ORIGINAL_HITS=0
SECONDARY_HITS=0
declare -A SEEN_INSTANCES=()

for i in $(seq 1 "$PROBE_LIMIT"); do
  instance="$(verify_task "$BASELINE_ID" "$BASE_TITLE" "$BASE_DESCRIPTION" 12.13)"
  SEEN_INSTANCES["$instance"]=1

  if [[ "$instance" == "$ORIGINAL_IP/"* ]]; then
    ORIGINAL_HITS=$((ORIGINAL_HITS + 1))
  elif [[ "$instance" == "$SECONDARY_IP/"* ]]; then
    SECONDARY_HITS=$((SECONDARY_HITS + 1))
  else
    fail "请求返回了未识别的实例标识：$instance"
  fi

  if (( ORIGINAL_HITS > 0 && SECONDARY_HITS > 0 )); then
    break
  fi
done

(( ORIGINAL_HITS > 0 )) || fail "未观察到原实例处理 Gateway 请求"
(( SECONDARY_HITS > 0 )) || fail "未观察到新增实例处理 Gateway 请求"

echo "原实例处理次数：$ORIGINAL_HITS"
echo "新增实例处理次数：$SECONDARY_HITS"
echo "双实例 Gateway 请求分配：PASS"
echo "阶段 2：PASS"

log "阶段 3：停止原实例并验证故障转移"

docker stop "$ORIGINAL_ID" >/dev/null
echo "已停止原实例：$ORIGINAL_ID"

sleep "$DISCOVERY_WAIT"
wait_instance_count 1

# 停止原实例后，基线记录必须由新增实例读取。
verify_task_retry "$BASELINE_ID" "$BASE_TITLE" "$BASE_DESCRIPTION" 12.13 "$SECONDARY_IP" >/dev/null

FAILOVER_ID="$(create_task "$FAILOVER_TITLE" "$FAILOVER_DESCRIPTION" 12.14)"
verify_task_retry "$FAILOVER_ID" "$FAILOVER_TITLE" "$FAILOVER_DESCRIPTION" 12.14 "$SECONDARY_IP" >/dev/null

echo "故障转移任务 ID：$FAILOVER_ID"
echo "原记录读取、新记录创建与读取：PASS"
echo "阶段 3：PASS"

log "阶段 4：恢复原实例并缩容至单实例"

docker start "$ORIGINAL_ID" >/dev/null
wait_healthy "$ORIGINAL_ID"

sleep "$DISCOVERY_WAIT"

docker compose up -d --scale task-service=1 --no-recreate task-service
wait_instance_count 1
sleep "$DISCOVERY_WAIT"

# 最终核对缩容后的两条业务记录，不要求 Compose 必须保留特定副本。
mapfile -t FINAL_IDS < <(docker compose ps -q task-service)
FINAL_ID="${FINAL_IDS[0]}"
FINAL_NAME="$(docker inspect -f '{{.Name}}' "$FINAL_ID" | sed 's#^/##')"

verify_task_retry "$BASELINE_ID" "$BASE_TITLE" "$BASE_DESCRIPTION" 12.13 >/dev/null
verify_task_retry "$FAILOVER_ID" "$FAILOVER_TITLE" "$FAILOVER_DESCRIPTION" 12.14 >/dev/null

echo "最终保留实例：$FINAL_NAME"
echo "最终实例 ID：$FINAL_ID"
echo "两条记录 ID 与关键字段核对：PASS"
echo "阶段 4：PASS"

SUCCESS=1

log "四阶段验证全部完成"

echo "阶段 1：单实例基线 PASS"
echo "阶段 2：双实例请求分配 PASS"
echo "阶段 3：停止原实例后的读写 PASS"
echo "阶段 4：恢复并缩容后的数据一致性 PASS"
echo
echo "实验批次：$RUN_ID"
echo "基线任务 ID：$BASELINE_ID"
echo "故障转移任务 ID：$FAILOVER_ID"
echo "原容器名称：$ORIGINAL_NAME"
echo "原容器 ID：$ORIGINAL_ID"
echo "原容器 IP：$ORIGINAL_IP"
echo "新增容器名称：$SECONDARY_NAME"
echo "新增容器 IP：$SECONDARY_IP"
echo "最终实例数量：1"
