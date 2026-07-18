#!/usr/bin/env bash
# =============================================================================
# ops.sh — ops-toolkit 统一入口（子命令模式，类似 git / docker）
# 好处：用户只记一个入口；新增工具只需加一个 bin/xxx.sh + 一行 case。
# 用法: ./ops.sh <command> [options]
# =============================================================================
set -euo pipefail
VERSION="1.0.0"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
LIB_DIR="$(dirname "$SCRIPT_DIR")/lib"

# shellcheck source=../lib/common.sh
source "$LIB_DIR/common.sh"

usage() {
  cat <<EOF
ops-toolkit v${VERSION} — 运维小工具集

用法:
  ops.sh <command> [options]

命令:
  sysinfo       采集系统信息（CPU / 内存 / 磁盘 / 网络）
  logclean      按时间或大小清理旧日志（默认 dry-run 安全预览）
  disk-monitor  监控磁盘使用率，超阈值告警（钉钉 webhook）
  help          显示本帮助
  version       显示版本号

示例:
  ops.sh sysinfo
  ops.sh sysinfo -f json
  ops.sh logclean --dry-run -d 7 -p '*.log'
  ops.sh disk-monitor -t 80
  ops.sh disk-monitor -t 90 -m /data

配置:
  复制 config/ops.conf.example 为 config/ops.conf 并按需修改。
EOF
}

main() {
  local cmd="${1:-help}"
  # 取走子命令，剩余参数透传给子脚本
  if [[ $# -gt 0 ]]; then shift; fi

  case "$cmd" in
    sysinfo)      bash "$SCRIPT_DIR/sysinfo.sh" "$@" ;;
    logclean)     bash "$SCRIPT_DIR/logclean.sh" "$@" ;;
    disk-monitor) bash "$SCRIPT_DIR/disk-monitor.sh" "$@" ;;
    help|-h|--help)       usage ;;
    version|-v|--version) echo "ops-toolkit v$VERSION" ;;
    *) log_error "未知命令: $cmd"; usage; exit 1 ;;
  esac
}

main "$@"
