#!/usr/bin/env bash

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
DEFAULT_ARCHIVE_DIR="$SCRIPT_DIR"
USER_HOME="${HOME:-/home/waterskin}"

info() { printf '[INFO] %s\n' "$*"; }
warn() { printf '[WARN] %s\n' "$*"; }
err() { printf '[ERR ] %s\n' "$*" >&2; }

verify_hash() {
  local sha_file="$1"
  if command -v sha256sum >/dev/null 2>&1; then
    (cd "$(dirname "$sha_file")" && sha256sum -c "$(basename "$sha_file")")
  elif command -v shasum >/dev/null 2>&1; then
    local archive expected got
    archive="$(basename "${sha_file%.sha256}")"
    expected="$(awk '{print $1}' "$sha_file")"
    got="$(shasum -a 256 "$(dirname "$sha_file")/$archive" | awk '{print $1}')"
    [[ "$expected" == "$got" ]] || { err 'SHA256 校验失败。'; exit 1; }
    info 'SHA256 校验通过。'
  else
    warn '未找到 sha256sum 或 shasum，跳过 hash 校验。'
  fi
}

find_archives() {
  mapfile -t ARCHIVES < <(ls -1t "$DEFAULT_ARCHIVE_DIR"/openclaw-backup-*.tar.gz 2>/dev/null || true)
  if [[ ${#ARCHIVES[@]} -eq 0 ]]; then
    err "未在 $DEFAULT_ARCHIVE_DIR 找到备份包（openclaw-backup-*.tar.gz）。"
    exit 1
  fi
}

choose_archive() {
  local input
  printf '\n可用备份包（按时间倒序）:\n'
  local i=1
  local a
  for a in "${ARCHIVES[@]}"; do
    printf '  %d) %s\n' "$i" "$a"
    ((i++))
  done

  read -r -p "选择备份包编号 [默认1]: " input
  input="${input:-1}"

  if ! [[ "$input" =~ ^[0-9]+$ ]] || (( input < 1 || input > ${#ARCHIVES[@]} )); then
    err '无效编号。'
    exit 1
  fi

  ARCHIVE_FILE="${ARCHIVES[$((input-1))]}"
  SHA_FILE="$ARCHIVE_FILE.sha256"
}

verify_archive() {
  info "已选择: $ARCHIVE_FILE"

  if [[ -f "$SHA_FILE" ]]; then
    info '发现 SHA256 校验文件，开始校验...'
    verify_hash "$SHA_FILE"
  else
    warn '未找到 .sha256 校验文件，跳过校验。'
  fi

  info '检查压缩包完整性...'
  tar -tzf "$ARCHIVE_FILE" >/dev/null
}

preview_archive() {
  local input
  read -r -p '是否预览前40条归档内容? [y/N]: ' input
  if [[ "${input:-N}" =~ ^[Yy]$ ]]; then
    tar -tzf "$ARCHIVE_FILE" | sed -n '1,40p'
    printf '\n'
  fi
}

choose_mode() {
  local choice
  printf '恢复模式:\n'
  printf '1) 安全恢复（解压到新目录，推荐）\n'
  printf '2) 原位恢复（直接覆盖系统路径，危险）\n\n'

  while true; do
    read -r -p '请选择恢复模式 [1/2，默认1]: ' choice
    choice="${choice:-1}"
    case "$choice" in
      1) RESTORE_MODE='safe'; return 0 ;;
      2) RESTORE_MODE='inplace'; return 0 ;;
      *) warn '无效输入，请输入 1 或 2。' ;;
    esac
  done
}

safe_restore() {
  local ts target
  ts="$(date '+%Y%m%d-%H%M%S')"
  target="$DEFAULT_ARCHIVE_DIR/restore-$ts"
  mkdir -p "$target"

  info "安全恢复到: $target"
  tar -xzf "$ARCHIVE_FILE" -C "$target"
  info '已完成安全恢复。你可以先检查文件再手动替换。'
  printf '\n后续可用示例：\n'
  printf '  ls "%s%s"\n' "$target" "$USER_HOME/.openclaw"
}

inplace_restore() {
  local confirm
  warn '你选择了原位恢复，这会覆盖现有文件。'
  warn '建议先停止网关后执行，并确保当前有可回滚备份。'
  read -r -p '输入 YES 确认原位恢复: ' confirm
  if [[ "$confirm" != 'YES' ]]; then
    warn '已取消原位恢复。'
    exit 0
  fi

  info '开始原位恢复到 / ...'
  tar -xzf "$ARCHIVE_FILE" -C /
  info '原位恢复完成。建议执行: openclaw doctor'
}

main() {
  find_archives
  choose_archive
  verify_archive
  preview_archive
  choose_mode

  case "$RESTORE_MODE" in
    safe) safe_restore ;;
    inplace) inplace_restore ;;
  esac
}

main "$@"
