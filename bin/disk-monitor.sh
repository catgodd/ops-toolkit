#!/usr/bin/env bash
# =============================================================================
# disk-monitor.sh — 磁盘使用率监控与告警
# 遍历所有（或指定）挂载点，使用率超过阈值则本地提示并通过 webhook 告警。
# 用法: disk-monitor.sh [-t 阈值%] [-m 挂载点] [--no-alert]
# 设计点：
#   1. acquire_lock：定时任务场景下防止上一次还没跑完、下一次又起。
#   2. 阈值比较用纯整数运算（去掉 % 后比较），不依赖 bc，兼容性强。
#   3. --no-alert 用于本地调试，避免测试时真发告警轰炸钉钉群。
# =============================================================================
set -euo pipefail
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=../lib/common.sh
source "$SCRIPT_DIR/../lib/common.sh"
require_cmd df awk

THRESHOLD=80
MOUNT=""
NO_ALERT=0

# 同时支持短选项与 --no-alert 长选项
while getopts ":ht:m:-:" opt; do
  case "$opt" in
    h)  echo "用法: disk-monitor.sh [-t 阈值%] [-m 挂载点] [--no-alert]"; exit 0 ;;
    t)  THRESHOLD="$OPTARG" ;;
    m)  MOUNT="$OPTARG" ;;
    -)  case "$OPTARG" in
          no-alert) NO_ALERT=1 ;;
          *) die "未知长选项: --$OPTARG" ;;
        esac ;;
    :)  die "选项 -$OPTARG 需要参数" ;;
    \?) die "未知选项: -$OPTARG" ;;
  esac
done

[[ "$THRESHOLD" =~ ^[0-9]+$ ]] || die "阈值必须为整数: $THRESHOLD"

acquire_lock "/tmp/ops-disk-monitor.lock"

# 构造 df 数据源：限定挂载点或全盘
if [[ -n "$MOUNT" ]]; then
  df_line=$(df -P -h "$MOUNT" 2>/dev/null) || die "挂载点不存在: $MOUNT"
  src=$(echo "$df_line" | awk 'NR>1')
else
  src=$(df -P -h 2>/dev/null | awk 'NR>1')
fi

alerts=()
while IFS= read -r line; do
  [[ -z "$line" ]] && continue
  use=$(echo "$line" | awk '{print $5}' | tr -d '%')
  mountp=$(echo "$line" | awk '{print $6}')
  if [[ "$use" -gt "$THRESHOLD" ]]; then
    msg="磁盘告警: $mountp 使用率 ${use}%（阈值 ${THRESHOLD}%）"
    log_warn "$msg"
    alerts+=("$msg")
  fi
done <<< "$src"

if [[ ${#alerts[@]} -eq 0 ]]; then
  log_info "所有磁盘使用率均在阈值(${THRESHOLD}%)以内。"
else
  if [[ $NO_ALERT -eq 0 ]]; then
    for m in "${alerts[@]}"; do
      send_alert "$m"
    done
  else
    log_info "已跳过 webhook 告警（--no-alert）。"
  fi
fi
