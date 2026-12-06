#!/usr/bin/env bash
# Updates One Hub on this Mac to the latest main: backup, pull, install, restart.
#   bash scripts/update-mac.sh
set -euo pipefail
cd "$(dirname "$0")/.."

echo "==> Backup data dulu"
bash scripts/backup.sh

echo "==> Ambil versi terbaru"
git pull --ff-only

echo "==> Pasang dependensi"
npm ci --omit=dev

echo "==> Restart One Hub"
pm2 startOrReload ecosystem.config.js
pm2 save
pm2 status
echo "Selesai. One Hub sudah versi terbaru."
