#!/usr/bin/env bash
# =============================================================================
# smoke.sh — 冒烟测试：验证公共函数库可加载且基本函数可用
# 用法: tests/smoke.sh
# =============================================================================
set -euo pipefail
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=../lib/common.sh
source "$SCRIPT_DIR/../lib/common.sh"

log_info "smoke test: common.sh 加载成功"
require_cmd bash
log_info "smoke test: require_cmd 正常"
send_alert "smoke test 告警（无 webhook 应为本地提示）"
log_info "smoke test: 全部通过 ✅"
