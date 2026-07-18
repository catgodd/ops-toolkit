#!/usr/bin/env bash
# =============================================================================
# logclean.sh — 日志清理
# 按"修改时间"或"文件大小"批量清理旧日志；默认 dry-run（只列不删），防止误删。
# 用法: logclean.sh [--dry-run|--apply] [-d 天数] [-s 大小] [-p 通配符] [-D 目录] ...
# 设计点：
#   1. 默认 dry-run：任何破坏性操作前先让人看到"会删哪些"，是运维安全底线。
#   2. -D 可多次：首次出现覆盖默认目录，之后追加，灵活组合。
#   3. find 表达式动态拼数组，避免字符串拼接引发的引号/空格地狱。
# =============================================================================
set -euo pipefail
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=../lib/common.sh
source "$SCRIPT_DIR/../lib/common.sh"
require_cmd find

DRY_RUN=1             # 默认只预览，避免误删
OLDER_THAN=7          # 修改时间早于 N 天
SIZE_THRESHOLD=""     # 例如 100M / 1G；为空则不按大小
PATTERN="*.log"
TARGET_DIRS=("/var/log")
DIRS_SET=0            # 是否已用 -D 自定义目录

# 长选项 + 短选项混合解析
while [[ $# -gt 0 ]]; do
  case "$1" in
    --dry-run) DRY_RUN=1; shift ;;
    --apply)   DRY_RUN=0; shift ;;
    -d) OLDER_THAN="$2"; shift 2 ;;
    -s) SIZE_THRESHOLD="$2"; shift 2 ;;
    -p) PATTERN="$2"; shift 2 ;;
    -D) if [[ $DIRS_SET -eq 0 ]]; then TARGET_DIRS=("$2"); DIRS_SET=1; else TARGET_DIRS+=("$2"); fi; shift 2 ;;
    -h|--help)
      cat <<'EOF'
用法: logclean.sh [--dry-run|--apply] [-d 天数] [-s 大小] [-p 通配符] [-D 目录]

  --dry-run   只列出将要删除的文件（默认，安全）
  --apply     真正删除
  -d N        删除修改时间早于 N 天的文件（默认 7）
  -s SIZE     同时删除大于 SIZE 的文件（如 100M, 1G）
  -p PATTERN  文件名通配符（默认 *.log）
  -D DIR      目标目录（可多次指定；首次出现会替换默认 /var/log）

示例:
  logclean.sh --dry-run -d 7 -p '*.log' -D /var/log
  logclean.sh --apply -d 30 -s 500M
EOF
      exit 0 ;;
    *) die "未知参数: $1" ;;
  esac
done

[[ "$OLDER_THAN" =~ ^[0-9]+$ ]] || die "-d 必须为非负整数: $OLDER_THAN"

log_info "模式: $([[ $DRY_RUN -eq 1 ]] && echo dry-run || echo apply)"
log_info "目录: ${TARGET_DIRS[*]}  通配: $PATTERN  早于: ${OLDER_THAN}天$([[ -n $SIZE_THRESHOLD ]] && echo "  大于: $SIZE_THRESHOLD")"

# 校验目录存在（早失败，避免 find 静默忽略不存在的路径）
for d in "${TARGET_DIRS[@]}"; do
  [[ -d "$d" ]] || die "目录不存在: $d"
done

# 构建 find 表达式（用数组，安全处理空格与特殊字符）
find_expr=(-type f -name "$PATTERN" -mtime "+$OLDER_THAN")
if [[ -n "$SIZE_THRESHOLD" ]]; then
  find_expr+=(-size "+$SIZE_THRESHOLD")
fi

candidates=$(find "${TARGET_DIRS[@]}" "${find_expr[@]}" 2>/dev/null)

if [[ -z "$candidates" ]]; then
  log_info "没有符合条件的文件。"
  exit 0
fi

if [[ $DRY_RUN -eq 1 ]]; then
  log_info "以下文件将被清理（dry-run，未真正删除）:"
  echo "$candidates"
else
  count=0
  while IFS= read -r f; do
    if rm -f "$f"; then
      log_info "已删除: $f"
      count=$((count + 1))
    else
      log_warn "删除失败: $f"
    fi
  done <<< "$candidates"
  log_info "共删除 $count 个文件。"
fi
