# openclawbak

Interactive backup and restore toolkit for OpenClaw state.

简体中文说明：这是一个用于 OpenClaw 的交互式备份/恢复脚本集合，适合个人用户快速做可校验备份与安全恢复。

## Features

- Interactive backup profiles:
  - 必须备份 (must)
  - 可选备份 (optional)
  - 全量备份 (full)
- Backup archive with checksum and manifest
- Interactive restore with safe mode and in-place mode
- One menu entrypoint (`openclaw_bakctl.sh`) for daily use
- Portable path handling via `$HOME` and `OPENCLAW_STATE_DIR`

## Project files

- `openclaw_bakctl.sh` - controller menu (recommended entrypoint)
- `openclaw_backup.sh` - interactive backup
- `openclaw_restore.sh` - interactive restore
- `.gitignore` - ignore backup artifacts
- `LICENSE` - MIT

## Requirements

- Bash
- `tar`
- `sha256sum` (preferred) or `shasum -a 256`

## Quick start

```bash
chmod +x openclaw_backup.sh openclaw_restore.sh openclaw_bakctl.sh
./openclaw_bakctl.sh
```

## Typical usage

### 1) Create backup

```bash
./openclaw_bakctl.sh
# choose: 1) 创建备份
```

### 2) Verify latest backup

```bash
./openclaw_bakctl.sh
# choose: 3) 校验最新备份
```

### 3) Restore backup

```bash
./openclaw_bakctl.sh
# choose: 2) 恢复备份
```

## Environment

- `OPENCLAW_STATE_DIR` (optional): override OpenClaw state directory
  - default: `$HOME/.openclaw`

Example:

```bash
OPENCLAW_STATE_DIR="$HOME/.openclaw" ./openclaw_backup.sh
```

## Backup output

By default, output is written into the script directory:

- `openclaw-backup-<profile>-<timestamp>.tar.gz`
- `openclaw-backup-<profile>-<timestamp>.tar.gz.sha256`
- `openclaw-backup-<profile>-<timestamp>.manifest.txt`

## Safety model

- Restore has two modes:
  - `safe` (recommended): extract into a new directory first
  - `inplace` (dangerous): extract directly to `/` after explicit `YES`
- Always verify checksum before restore
- Prefer safe restore for inspection before overwrite

## Recommended workflow

1. Run backup from controller.
2. Verify latest backup from controller.
3. Test safe restore to a temporary directory.
4. Use in-place restore only when absolutely needed.

## Security notes

- Backups may contain secrets/tokens (`credentials`, channel auth, config).
- Store archives in encrypted storage.
- Never commit backup archives to Git.

## Publish to GitHub (new users)

```bash
git init
git add .
git commit -m "feat: add interactive OpenClaw backup/restore toolkit"
git branch -M main
git remote add origin <YOUR_REPO_URL>
git push -u origin main
```

## License

MIT (see `LICENSE`).
