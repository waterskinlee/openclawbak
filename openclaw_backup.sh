#!/usr/bin/env bash

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
DEFAULT_DEST_DIR="$SCRIPT_DIR"
USER_HOME="${HOME:-/home/waterskin}"
STATE_DIR="${OPENCLAW_STATE_DIR:-$USER_HOME/.openclaw}"

MUST_PATHS=(
  "$STATE_DIR/openclaw.json"
  "$STATE_DIR/agents"
  "$STATE_DIR/workspaces"
  "$STATE_DIR/cron/jobs.json"
  "$STATE_DIR/credentials"
  "$STATE_DIR/devices"
  "$STATE_DIR/telegram"
)

OPTIONAL_PATHS=(
  "$STATE_DIR/workspace/memory"
  "$USER_HOME/openclaw-skill"
  "$USER_HOME/openclaw-weekly-checklist.md"
)

FULL_PATHS=(
  "$STATE_DIR"
  "$USER_HOME/openclaw-skill"
  "$USER_HOME/openclaw-weekly-checklist.md"
)

info() { printf '[INFO] %s\n' "$*"; }
warn() { printf '[WARN] %s\n' "$*"; }
err() { printf '[ERR ] %s\n' "$*" >&2; }

hash_file() {
  local file="$1"
  if command -v sha256sum >/dev/null 2>&1; then
    sha256sum "$file"
  elif command -v shasum >/dev/null 2>&1; then
    shasum -a 256 "$file"
  else
    err '未找到 sha256sum 或 shasum，无法生成校验文件。'
    exit 1
  fi
}

require_tools() {
  command -v tar >/dev/null 2>&1 || { err '缺少 tar 命令。'; exit 1; }
}

print_menu() {
  printf '\nOpenClaw Backup Menu\n'
  printf '1) 必须备份\n'
  printf '2) 可选备份\n'
  printf '3) 全量备份\n\n'
}

choose_profile() {
  local choice
  while true; do
    print_menu
    read -r -p '请选择备份模式 [1/2/3]: ' choice
    case "$choice" in
      1) BACKUP_PROFILE='must'; SELECTED_PATHS=("${MUST_PATHS[@]}"); return 0 ;;
      2) BACKUP_PROFILE='optional'; SELECTED_PATHS=("${OPTIONAL_PATHS[@]}"); return 0 ;;
      3) BACKUP_PROFILE='full'; SELECTED_PATHS=("${FULL_PATHS[@]}"); return 0 ;;
      *) warn '无效输入，请输入 1/2/3。' ;;
    esac
  done
}

choose_destination() {
  local input
  read -r -p "请输入备份输出目录 [默认: $DEFAULT_DEST_DIR]: " input
  DEST_DIR="${input:-$DEFAULT_DEST_DIR}"

  if [[ ! -d "$DEST_DIR" ]]; then
    read -r -p "目录不存在，是否创建? [Y/n]: " input
    if [[ "${input:-Y}" =~ ^[Yy]$ ]]; then
      mkdir -p "$DEST_DIR"
      info "已创建目录: $DEST_DIR"
    else
      err '已取消：输出目录不存在。'
      exit 1
    fi
  fi
}

collect_existing_paths() {
  EXISTING_PATHS=()
  MISSING_PATHS=()

  local p
  for p in "${SELECTED_PATHS[@]}"; do
    if [[ -e "$p" ]]; then
      EXISTING_PATHS+=("$p")
    else
      MISSING_PATHS+=("$p")
    fi
  done

  if [[ ${#EXISTING_PATHS[@]} -eq 0 ]]; then
    err '没有可备份的有效路径，已退出。'
    exit 1
  fi
}

preview_selection() {
  printf '\n备份模式: %s\n' "$BACKUP_PROFILE"
  printf '输出目录: %s\n' "$DEST_DIR"
  printf '\n将备份以下路径:\n'
  local p
  for p in "${EXISTING_PATHS[@]}"; do
    printf '  - %s\n' "$p"
  done

  if [[ ${#MISSING_PATHS[@]} -gt 0 ]]; then
    printf '\n以下路径不存在，已自动跳过:\n'
    for p in "${MISSING_PATHS[@]}"; do
      printf '  - %s\n' "$p"
    done
  fi

  printf '\n'
  read -r -p '确认开始备份? [Y/n]: ' ANSWER
  if [[ ! "${ANSWER:-Y}" =~ ^[Yy]$ ]]; then
    warn '用户取消备份。'
    exit 0
  fi
}

write_manifest() {
  MANIFEST_FILE="$DEST_DIR/openclaw-backup-${BACKUP_PROFILE}-${TIMESTAMP}.manifest.txt"
  {
    printf 'backup_time=%s\n' "$(date '+%Y-%m-%d %H:%M:%S %z')"
    printf 'profile=%s\n' "$BACKUP_PROFILE"
    printf 'archive=%s\n' "$ARCHIVE_FILE"
    printf 'source_count=%s\n' "${#EXISTING_PATHS[@]}"
    printf '\n[existing_paths]\n'
    printf '%s\n' "${EXISTING_PATHS[@]}"
    if [[ ${#MISSING_PATHS[@]} -gt 0 ]]; then
      printf '\n[missing_paths]\n'
      printf '%s\n' "${MISSING_PATHS[@]}"
    fi
  } > "$MANIFEST_FILE"
}

create_archive() {
  ARCHIVE_FILE="$DEST_DIR/openclaw-backup-${BACKUP_PROFILE}-${TIMESTAMP}.tar.gz"

  local rel=()
  local p
  for p in "${EXISTING_PATHS[@]}"; do
    rel+=("${p#/}")
  done

  info '开始压缩备份...'
  tar -C / -czf "$ARCHIVE_FILE" "${rel[@]}"

  SHA_FILE="$ARCHIVE_FILE.sha256"
  hash_file "$ARCHIVE_FILE" > "$SHA_FILE"

  tar -tzf "$ARCHIVE_FILE" >/dev/null
}

print_result() {
  printf '\n备份完成。\n'
  printf '归档文件: %s\n' "$ARCHIVE_FILE"
  printf '校验文件: %s\n' "$SHA_FILE"
  printf '清单文件: %s\n' "$MANIFEST_FILE"
  printf '\n校验命令:\n'
  printf '  sha256sum -c "%s"\n' "$SHA_FILE"
  printf '\n解压示例(到临时目录):\n'
  printf '  mkdir -p "%s/restore-test" && tar -xzf "%s" -C "%s/restore-test"\n' "$DEST_DIR" "$ARCHIVE_FILE" "$DEST_DIR"
}

main() {
  require_tools
  TIMESTAMP="$(date '+%Y%m%d-%H%M%S')"
  choose_profile
  choose_destination
  collect_existing_paths
  preview_selection
  create_archive
  write_manifest
  print_result
}

main "$@"
