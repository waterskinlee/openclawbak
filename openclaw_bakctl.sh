#!/usr/bin/env bash

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
BACKUP_SH="$SCRIPT_DIR/openclaw_backup.sh"
RESTORE_SH="$SCRIPT_DIR/openclaw_restore.sh"

info() { printf '[INFO] %s\n' "$*"; }
warn() { printf '[WARN] %s\n' "$*"; }
err() { printf '[ERR ] %s\n' "$*" >&2; }

require_scripts() {
  [[ -x "$BACKUP_SH" ]] || { err "缺少或不可执行: $BACKUP_SH"; exit 1; }
  [[ -x "$RESTORE_SH" ]] || { err "缺少或不可执行: $RESTORE_SH"; exit 1; }
}

list_archives() {
  mapfile -t archives < <(ls -1t "$SCRIPT_DIR"/openclaw-backup-*.tar.gz 2>/dev/null || true)
  if [[ ${#archives[@]} -eq 0 ]]; then
    warn '未找到备份包。'
    return 0
  fi

  printf '\n备份包列表（新 -> 旧）:\n'
  local i=1
  local a
  for a in "${archives[@]}"; do
    printf '  %d) %s\n' "$i" "$a"
    ((i++))
  done
  printf '\n'
}

verify_latest() {
  local latest sha
  mapfile -t archives < <(ls -1t "$SCRIPT_DIR"/openclaw-backup-*.tar.gz 2>/dev/null || true)
  latest="${archives[0]:-}"
  if [[ -z "$latest" ]]; then
    warn '没有可校验的备份包。'
    return 0
  fi

  info "最新备份: $latest"
  sha="$latest.sha256"

  if [[ -f "$sha" ]]; then
    info '开始 SHA256 校验...'
    if command -v sha256sum >/dev/null 2>&1; then
      (cd "$SCRIPT_DIR" && sha256sum -c "$(basename "$sha")")
    elif command -v shasum >/dev/null 2>&1; then
      local expected got
      expected="$(awk '{print $1}' "$sha")"
      got="$(shasum -a 256 "$latest" | awk '{print $1}')"
      [[ "$expected" == "$got" ]] || { err 'SHA256 校验失败。'; return 1; }
      info 'SHA256 校验通过。'
    else
      warn '未找到 sha256sum 或 shasum，跳过 hash 校验。'
    fi
  else
    warn '未找到 SHA256 文件，跳过 hash 校验。'
  fi

  info '检查 tar 包完整性...'
  tar -tzf "$latest" >/dev/null
  info '校验完成。'
}

menu() {
  printf '\nOpenClaw Backup Controller\n'
  printf '1) 创建备份\n'
  printf '2) 恢复备份\n'
  printf '3) 校验最新备份\n'
  printf '4) 列出备份清单\n'
  printf '5) 退出\n\n'
}

main() {
  require_scripts

  local choice
  while true; do
    menu
    read -r -p '请选择操作 [1-5]: ' choice
    case "$choice" in
      1) "$BACKUP_SH" ;;
      2) "$RESTORE_SH" ;;
      3) verify_latest ;;
      4) list_archives ;;
      5) info '已退出。'; exit 0 ;;
      *) warn '无效输入，请输入 1-5。' ;;
    esac
  done
}

main "$@"
