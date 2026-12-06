#!/usr/bin/env bash
# Backs up One Hub's data (db.json + uploaded photos) to ~/OneHub-backups and keeps the newest 30.
# Run daily by pm2 ("onehub-backup"); run it by hand before anything risky: bash scripts/backup.sh
set -euo pipefail
cd "$(dirname "$0")/.."

env_get() { node scripts/get-env.js "$1" .env; }
expand() { local p="$1"; p="${p/#\~/$HOME}"; case "$p" in /*) echo "$p" ;; *) echo "$PWD/$p" ;; esac; }

DATA_FILE="$(env_get DATA_FILE)"; DATA_FILE="$(expand "${DATA_FILE:-data/db.json}")"
UPLOAD_DIR="$(env_get UPLOAD_DIR)"; UPLOAD_DIR="$(expand "${UPLOAD_DIR:-data/uploads}")"
DEST="${ONEHUB_BACKUP_DIR:-$HOME/OneHub-backups}"
KEEP="${ONEHUB_BACKUP_KEEP:-30}"

if [ ! -f "$DATA_FILE" ]; then
  echo "[backup] nothing to back up yet ($DATA_FILE does not exist)"
  exit 0
fi

mkdir -p "$DEST"
STAMP="$(date +%Y%m%d-%H%M%S)"
STAGE="$(mktemp -d)"
trap 'rm -rf "$STAGE"' EXIT
mkdir -p "$STAGE/onehub-$STAMP"
cp "$DATA_FILE" "$STAGE/onehub-$STAMP/db.json"
if [ -d "$UPLOAD_DIR" ]; then cp -R "$UPLOAD_DIR" "$STAGE/onehub-$STAMP/uploads"; fi
tar -czf "$DEST/onehub-$STAMP.tar.gz" -C "$STAGE" "onehub-$STAMP"
echo "[backup] saved $DEST/onehub-$STAMP.tar.gz"

# Keep only the newest $KEEP archives (our own fixed-format file names, so ls is safe here).
# shellcheck disable=SC2012
ls -1t "$DEST"/onehub-*.tar.gz 2>/dev/null | tail -n +"$((KEEP + 1))" | while IFS= read -r old; do rm -f "$old"; done
