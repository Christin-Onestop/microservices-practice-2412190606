#!/usr/bin/env bash
set -euo pipefail

PROFILE="${1:-}"
EXPECTED_MAINTENANCE_MODE="${2:-}"

if [[ "$PROFILE" != "dev" && "$PROFILE" != "test" ]]; then
    echo "用法：./scripts/config-test.sh dev|test [true|false]"
    exit 1
fi

if [[ -n "$EXPECTED_MAINTENANCE_MODE" &&
      "$EXPECTED_MAINTENANCE_MODE" != "true" &&
      "$EXPECTED_MAINTENANCE_MODE" != "false" ]]; then
    echo "维护模式参数只能是 true 或 false"
    exit 1
fi

SOURCE="nacos-${PROFILE}"

if [[ "$PROFILE" == "dev" ]]; then
    USER_REVISION="dev-002"
    OTHER_REVISION="dev-001"
else
    USER_REVISION="test-001"
    OTHER_REVISION="test-001"
fi

PASS_COUNT=0

check_config() {
    local service="$1"
    local port="$2"
    local expected_revision="$3"
    local result

    echo "========== $service =========="

    result=$(docker compose exec -T "$service" \
        sh -c "curl -fsS http://localhost:${port}/actuator/info")

    echo "$result"

    if ! grep -q "\"source\":\"${SOURCE}\"" <<< "$result"; then
        echo "FAIL: $service 配置来源不正确"
        return 1
    fi

    if ! grep -q "\"revision\":\"${expected_revision}\"" <<< "$result"; then
        echo "FAIL: $service 配置版本不正确"
        return 1
    fi

    if [[ -n "$EXPECTED_MAINTENANCE_MODE" &&
          ( "$service" == "user-service" ||
            "$service" == "user-service-2" ) ]]; then
        if ! grep -Eq \
            "\"maintenanceMode\"[[:space:]]*:[[:space:]]*${EXPECTED_MAINTENANCE_MODE}" \
            <<< "$result"; then
            echo "FAIL: $service 维护模式状态不正确"
            return 1
        fi
        echo "PASS: $service 配置及维护模式正确"
    else
        echo "PASS: $service 配置读取正确"
    fi

    PASS_COUNT=$((PASS_COUNT + 1))
}

check_config user-service 8081 "$USER_REVISION"
check_config user-service-2 8081 "$USER_REVISION"
check_config task-service 8082 "$OTHER_REVISION"
check_config payment-service 8083 "$OTHER_REVISION"
check_config gateway-service 8080 "$OTHER_REVISION"

echo
echo "配置中心测试完成：${PASS_COUNT} PASS / 0 FAIL（环境：${PROFILE}）"
