#!/usr/bin/env bash
# =============================================================================
# sysinfo.sh — 系统信息采集
# 采集 CPU / 内存 / 磁盘 / 网络，支持 table（默认，人看）与 json（程序消费）两种格式。
# 用法: sysinfo.sh [-h] [-f table|json]
# 设计点：
#   1. -f json 输出结构化数据，方便被其它脚本 / 监控平台二次采集。
#   2. /proc 与命令结合：load 取自 /proc/loadavg，内存取自 free，磁盘取自 df。
# =============================================================================
set -euo pipefail
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=../lib/common.sh
source "$SCRIPT_DIR/../lib/common.sh"
require_cmd awk df free hostname

FORMAT="table"

while getopts ":hf:" opt; do
  case "$opt" in
    h)  echo "用法: sysinfo.sh [-f table|json]"; exit 0 ;;
    f)  FORMAT="$OPTARG" ;;
    :)  die "选项 -$OPTARG 需要参数" ;;
    \?) die "未知选项: -$OPTARG" ;;
  esac
done

[[ "$FORMAT" == "table" || "$FORMAT" == "json" ]] || die "不支持的格式: $FORMAT（仅 table/json）"

# ---- 采集 ----
cpu_model=$(grep -m1 "model name" /proc/cpuinfo 2>/dev/null | cut -d: -f2 | sed 's/^ *//; s/"/\\"/g' || echo "N/A")
cpu_cores=$(grep -c "processor" /proc/cpuinfo 2>/dev/null || echo 0)
cpu_load=$(awk '{print $1, $2, $3}' /proc/loadavg 2>/dev/null || echo "N/A")

mem_total=$(free -m | awk '/^Mem:/ {print $2}')
mem_used=$(free -m  | awk '/^Mem:/ {print $3}')
mem_free=$(free -m  | awk '/^Mem:/ {print $4}')

hostname_val=$(hostname)
ip_addr=$(hostname -I 2>/dev/null | xargs || echo "N/A")

# 磁盘转 JSON 数组（每个挂载点一个对象）
disks_json=$(df -P -h 2>/dev/null | awk 'NR>1 {
  gsub(/"/,"\\\"",$0);
  printf "{\"fs\":\"%s\",\"size\":\"%s\",\"used\":\"%s\",\"avail\":\"%s\",\"use\":\"%s\",\"mount\":\"%s\"},", $1,$2,$3,$4,$5,$6
}' | sed 's/,$//')
disks_json="[${disks_json:-}]"

# ---- 输出 ----
if [[ "$FORMAT" == "json" ]]; then
  cat <<EOF
{
  "hostname": "$hostname_val",
  "cpu": { "model": "$cpu_model", "cores": $cpu_cores, "load_avg": "$cpu_load" },
  "memory_mb": { "total": $mem_total, "used": $mem_used, "free": $mem_free },
  "ip_addresses": "$ip_addr",
  "disks": $disks_json
}
EOF
else
  echo -e "${BOLD}=== 系统信息 ===${NC}"
  echo "主机名      : $hostname_val"
  echo "IP 地址     : $ip_addr"
  echo "CPU 型号    : $cpu_model"
  echo "CPU 核心数  : $cpu_cores"
  echo "负载(1/5/15): $cpu_load"
  echo "内存(MB)    : 总 $mem_total / 用 $mem_used / 闲 $mem_free"
  echo -e "\n${BOLD}=== 磁盘使用 ===${NC}"
  df -h -P 2>/dev/null | awk 'NR==1 || $NF ~ /^\//'
fi
