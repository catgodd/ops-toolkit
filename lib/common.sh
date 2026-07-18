#!/usr/bin/env bash
# =============================================================================
# common.sh — ops-toolkit 公共函数库
# 所有子脚本通过 source 引入本文件，复用日志 / 错误处理 / 告警等能力。
# 设计目标：统一风格、减少重复、便于维护与扩展。
# =============================================================================

# 严格模式：遇到未定义变量 / 管道错误 / 脚本错误立即退出，避免"静默失败"
set -euo pipefail

# ---- 颜色（非交互终端自动关闭颜色，避免日志文件出现乱码转义符） ----
if [[ -t 1 ]]; then
  readonly RED='\033[0;31m'
  readonly GREEN='\033[0;32m'
  readonly YELLOW='\033[0;33m'
  readonly BLUE='\033[0;34m'
  readonly BOLD='\033[1m'
  readonly NC='\033[0m'
else
  readonly RED='' GREEN='' YELLOW='' BLUE='' BOLD='' NC=''
fi

# ---- 日志函数（带时间戳，统一前缀，便于从输出里区分级别） ----
log_info()  { echo -e "${GREEN}[INFO]${NC}  $(date '+%Y-%m-%d %H:%M:%S') $*"; }
log_warn()  { echo -e "${YELLOW}[WARN]${NC}  $(date '+%Y-%m-%d %H:%M:%S') $*"; }
log_error() { echo -e "${RED}[ERROR]${NC} $(date '+%Y-%m-%d %H:%M:%S') $*"; }
log_debug() { [[ "${DEBUG:-0}" == "1" ]] && echo -e "${BLUE}[DEBUG]${NC} $(date '+%Y-%m-%d %H:%M:%S') $*"; }

# 致命错误：打印后退出
die() { log_error "$*"; exit 1; }

# ---- 依赖检查：缺失命令立即报错，而不是运行到一半才莫名其妙失败 ----
# 用法: require_cmd bash awk df
require_cmd() {
  local missing=()
  for c in "$@"; do
    command -v "$c" >/dev/null 2>&1 || missing+=("$c")
  done
  [[ ${#missing[@]} -eq 0 ]] || die "缺少必要命令: ${missing[*]}，请先安装"
}

# ---- 进程锁：防止同一脚本被定时任务并发重复执行（cron 常见坑） ----
# 用法: acquire_lock "/tmp/ops.lock"
acquire_lock() {
  local lockfile="$1"
  exec 200>"$lockfile"
  flock -n 200 || die "已有实例在运行，锁文件: $lockfile"
}

# ---- 加载配置文件（不存在也不报错，用默认值兜底） ----
# 用法: load_config "/path/to/ops.conf"
load_config() {
  local cfg="$1"
  if [[ -f "$cfg" ]]; then
    # shellcheck source=/dev/null
    source "$cfg"
    log_debug "已加载配置: $cfg"
  else
    log_debug "配置文件不存在，使用默认值: $cfg"
  fi
}

# ---- 告警发送：支持 webhook（默认钉钉文本格式），未配置则仅本地提示 ----
# 用法: send_alert "磁盘使用率超过阈值"
send_alert() {
  local msg="$1"
  local webhook="${ALERT_WEBHOOK:-}"
  if [[ -n "$webhook" ]]; then
    require_cmd curl
    local payload
    payload=$(printf '{"msgtype":"text","text":{"content":"[ops-toolkit] %s"}}' "$msg")
    if curl -s -m 5 -X POST "$webhook" \
        -H 'Content-Type: application/json' \
        -d "$payload" >/dev/null 2>&1; then
      log_info "告警已发送: $msg"
    else
      log_warn "告警发送失败（webhook 可能不可达）: $msg"
    fi
  else
    log_warn "未配置 ALERT_WEBHOOK，仅本地提示: $msg"
  fi
}
