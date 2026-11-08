#!/usr/bin/env bash

set -euo pipefail

BASE_URL="${BASE_URL:-http://localhost}"
NACOS_CONSOLE_URL="${NACOS_CONSOLE_URL:-http://localhost:18081}"

services=(
    "user-service:8081"
    "task-service:8082"
    "payment-service:8083"
)

echo "===== CampusRunner 微服务冒烟测试 ====="

# 检查 Nacos 控制台
echo
echo "检查 Nacos 控制台..."

if curl -fsS --max-time 5 "$NACOS_CONSOLE_URL/" -o /dev/null; then
    echo "[通过] Nacos 控制台可以访问"
else
    echo "[失败] Nacos 控制台无法访问"
    exit 1
fi

# 检查三个业务服务
for service in "${services[@]}"; do
    name="${service%%:*}"
    port="${service##*:}"
    url="${BASE_URL}:${port}/actuator/health"

    echo
    echo "检查 ${name} ..."

    response=$(curl -fsS --max-time 5 "$url") || {
        echo "[失败] ${name} 无法访问"
        exit 1
    }

    if echo "$response" | grep -q '"status":"UP"'; then
        echo "[通过] ${name} 状态正常"
    else
        echo "[失败] ${name} 健康状态异常"
        echo "$response"
        exit 1
    fi
done

echo
echo "===== 所有检查通过！ ====="