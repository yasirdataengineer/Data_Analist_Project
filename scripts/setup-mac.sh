#!/usr/bin/env bash
# One-time setup of TJP-EJS One Hub on a Mac.
#
#   cd onehub && bash scripts/setup-mac.sh
#
# Installs what's missing (Homebrew, Node.js, cloudflared, pm2), creates .env (asks for the bot token
# and detects your Telegram ID), gives the app an HTTPS address through Cloudflare Tunnel, and runs
# app + bot + tunnel + daily backup under pm2 so everything comes back after a restart.
# Safe to run again: existing .env values and data are kept.
#
# Written for the bash 3.2 that ships with macOS (no bash 4 features).
set -euo pipefail
cd "$(dirname "$0")/.."
ROOT="$PWD"

bold() { printf '\033[1m%s\033[0m\n' "$*"; }
step() { printf '\n\033[1;34m==> %s\033[0m\n' "$*"; }
info() { printf '    %s\n' "$*"; }
warn() { printf '\033[33m    ! %s\033[0m\n' "$*"; }
die() { printf '\033[31m    x %s\033[0m\n' "$*" >&2; exit 1; }
ask() { local reply; read -r -p "    $1 " reply; printf '%s' "$reply"; }
yes_no() { # yes_no "Question?" default(y|n)
  local def="$2" hint reply
  if [ "$def" = "y" ]; then hint="[Y/n]"; else hint="[y/N]"; fi
  read -r -p "    $1 $hint " reply
  reply="${reply:-$def}"
  case "$reply" in y|Y|ya|Ya|YA|yes|Yes) return 0 ;; *) return 1 ;; esac
}
env_get() { node scripts/get-env.js "$1" .env; }
env_set() { node scripts/set-env.js "$1" "$2" .env; }
tg() { # tg <method> [query]  -> raw JSON from the Telegram Bot API
  curl -fsS --max-time 60 "https://api.telegram.org/bot${BOT_TOKEN}/$1${2:+?$2}"
}
json() { # json '<js expression on d>' < json
  node -e 'let s="";process.stdin.on("data",c=>s+=c).on("end",()=>{const d=JSON.parse(s);const v=('"$1"');if(v!==undefined&&v!==null)process.stdout.write(String(v))})'
}

if [ "$(uname -s)" != "Darwin" ] && [ "${ONEHUB_ALLOW_NON_MAC:-}" != "1" ]; then
  die "Skrip ini untuk macOS. Di Linux/VPS, lihat README bagian Menjalankan."
fi

bold "TJP-EJS One Hub — setup Mac"
info "Folder: $ROOT"

# --- 1. Tools ----------------------------------------------------------------------------------

step "1/7 Memeriksa alat yang dibutuhkan"

if ! command -v brew >/dev/null 2>&1; then
  for b in /opt/homebrew/bin/brew /usr/local/bin/brew; do
    if [ -x "$b" ]; then eval "$("$b" shellenv)"; break; fi
  done
fi
if ! command -v brew >/dev/null 2>&1; then
  warn "Homebrew belum terpasang (pengelola aplikasi untuk Mac, dari brew.sh)."
  yes_no "Pasang Homebrew sekarang? (akan meminta password Mac)" y || die "Homebrew diperlukan. Pasang dari https://brew.sh lalu jalankan skrip ini lagi."
  /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
  for b in /opt/homebrew/bin/brew /usr/local/bin/brew; do
    if [ -x "$b" ]; then eval "$("$b" shellenv)"; break; fi
  done
  command -v brew >/dev/null 2>&1 || die "Homebrew tidak ditemukan setelah instalasi. Buka Terminal baru lalu jalankan skrip ini lagi."
fi
info "Homebrew: $(brew --version | head -n 1)"

node_ok() { command -v node >/dev/null 2>&1 && node -e 'const [a,b]=process.versions.node.split(".").map(Number);process.exit(a>22||(a===22&&b>=9)?0:1)'; }
if ! node_ok; then
  info "Memasang Node.js terbaru..."
  if brew list node >/dev/null 2>&1; then brew upgrade node || true; else brew install node; fi
  hash -r
  node_ok || die "Butuh Node.js 22.9 atau lebih baru (sekarang: $(node -v 2>/dev/null || echo tidak ada))."
fi
info "Node.js: $(node -v)"

if ! command -v cloudflared >/dev/null 2>&1; then
  info "Memasang cloudflared..."
  brew install cloudflared
fi
info "cloudflared: $(cloudflared --version 2>&1 | head -n 1)"

if ! command -v pm2 >/dev/null 2>&1; then
  info "Memasang pm2..."
  npm install -g pm2
  hash -r
fi
info "pm2: $(pm2 -v)"

step "2/7 Memasang dependensi One Hub"
npm ci --omit=dev --no-audit --no-fund

# --- 2. .env -----------------------------------------------------------------------------------

step "3/7 Menyiapkan konfigurasi (.env)"
if [ ! -f .env ]; then
  cp .env.example .env
  info "Membuat .env dari .env.example"
else
  info ".env sudah ada; nilai yang sudah terisi tidak diubah."
fi
chmod 600 .env

# The bot must not be polling Telegram while we read updates below.
pm2 stop onehub-bot >/dev/null 2>&1 || true

BOT_TOKEN="$(env_get TELEGRAM_BOT_TOKEN)"
BOT_USERNAME=""
while :; do
  if [ -z "$BOT_TOKEN" ]; then
    info "Buat bot di Telegram: chat @BotFather, kirim /newbot, lalu salin token yang diberikan."
    read -r -s -p "    Tempel token bot (tidak akan tampil): " BOT_TOKEN; echo
  fi
  BOT_USERNAME="$(tg getMe | json 'd.ok ? d.result.username : ""' || true)"
  if [ -n "$BOT_USERNAME" ]; then break; fi
  warn "Token tidak valid atau Telegram tidak bisa dihubungi. Coba lagi."
  BOT_TOKEN=""
done
env_set TELEGRAM_BOT_TOKEN "$BOT_TOKEN"
env_set TELEGRAM_BOT_USERNAME "$BOT_USERNAME"
info "Bot: @$BOT_USERNAME"

if [ -z "$(env_get SESSION_SECRET)" ]; then
  env_set SESSION_SECRET "$(openssl rand -hex 32)"
  info "SESSION_SECRET dibuat otomatis"
fi

OWNER="$(env_get OWNER_TELEGRAM_IDS)"
if [ -z "$OWNER" ]; then
  bold ""
  bold "    Sekarang buka Telegram dan kirim /start ke @$BOT_USERNAME dari akun PEMILIK."
  info "Menunggu pesan (maks. 2 menit)..."
  # Skip anything sent before now.
  OFFSET="$(tg getUpdates 'timeout=0' | json 'd.result.length ? d.result[d.result.length-1].update_id + 1 : 0' || echo 0)"
  END=$(( $(date +%s) + 120 ))
  while [ -z "$OWNER" ] && [ "$(date +%s)" -lt "$END" ]; do
    UPD="$(tg getUpdates "timeout=20&offset=${OFFSET}" || true)"
    OWNER="$(printf '%s' "$UPD" | json '(d.result.find(u => u.message && u.message.chat.type === "private") || {message:{}}).message.from?.id' || true)"
    NAME="$(printf '%s' "$UPD" | json '(d.result.find(u => u.message && u.message.chat.type === "private") || {message:{}}).message.from?.first_name' || true)"
    NEXT="$(printf '%s' "$UPD" | json 'd.result.length ? d.result[d.result.length-1].update_id + 1 : ""' || true)"
    if [ -n "$NEXT" ]; then OFFSET="$NEXT"; fi
  done
  if [ -n "$OWNER" ]; then
    # Mark the update as read so the bot doesn't answer it again later.
    tg getUpdates "timeout=0&offset=${OFFSET}" >/dev/null || true
    info "Terdeteksi: ${NAME:-pengguna} (ID $OWNER)"
  else
    warn "Tidak ada pesan masuk."
    OWNER="$(ask 'Ketik ID Telegram pemilik (cek lewat @userinfobot), atau Enter untuk lewati:')"
  fi
  if [ -n "$OWNER" ]; then env_set OWNER_TELEGRAM_IDS "$OWNER"; fi
fi
[ -n "$(env_get OWNER_TELEGRAM_IDS)" ] || warn "OWNER_TELEGRAM_IDS kosong: belum ada yang bisa memberi akses. Isi nanti di .env."

PORT="$(env_get PORT)"; PORT="${PORT:-3000}"
if lsof -nP -iTCP:"$PORT" -sTCP:LISTEN >/dev/null 2>&1 && ! pm2 describe onehub >/dev/null 2>&1; then
  warn "Port $PORT sedang dipakai aplikasi lain."
  PORT="$(ask 'Port lain untuk One Hub (mis. 3100):')"
  [ -n "$PORT" ] || die "Port diperlukan."
fi
env_set PORT "$PORT"
env_set APP_INTERNAL_URL "http://localhost:$PORT"
if [ "$(env_get DEV_LOGIN)" = "1" ]; then env_set DEV_LOGIN 0; warn "DEV_LOGIN dimatikan (hanya untuk development)."; fi

# Data lives outside the code folder so a re-clone or cleanup never deletes it.
if [ -z "$(env_get DATA_FILE)" ]; then
  if [ -f "$ROOT/data/db.json" ]; then
    env_set DATA_FILE "$ROOT/data/db.json"
    env_set UPLOAD_DIR "$ROOT/data/uploads"
    info "Memakai data yang sudah ada di $ROOT/data"
  else
    mkdir -p "$HOME/OneHub-data/uploads"
    env_set DATA_FILE "$HOME/OneHub-data/db.json"
    env_set UPLOAD_DIR "$HOME/OneHub-data/uploads"
    info "Data disimpan di $HOME/OneHub-data"
  fi
fi

# --- 3. Tunnel ---------------------------------------------------------------------------------

step "4/7 Alamat HTTPS (Cloudflare Tunnel)"
MODE="$(env_get TUNNEL_MODE)"
if [ -z "$MODE" ]; then
  info "1) Cepat & gratis: alamat acak *.trycloudflare.com, BERUBAH setiap Mac/tunnel restart."
  info "   Bot otomatis mengikuti alamat baru, tapi aplikasi yang sudah 'dipasang' (PWA) perlu dibuka ulang dari bot."
  info "2) Domain sendiri (mis. hub.tjp.co.id): alamat tetap. Butuh domain yang sudah dikelola di Cloudflare."
  CHOICE="$(ask 'Pilih 1 atau 2 [1]:')"
  if [ "${CHOICE:-1}" = "2" ]; then MODE=named; else MODE=quick; fi
fi

if [ "$MODE" = "named" ]; then
  HOST="$(env_get TUNNEL_HOSTNAME)"
  while [ -z "$HOST" ]; do HOST="$(ask 'Alamat yang diinginkan (mis. hub.tjp.co.id):')"; done
  if [ ! -f "$HOME/.cloudflared/cert.pem" ]; then
    info "Browser akan terbuka: login ke Cloudflare dan pilih domain Anda."
    cloudflared tunnel login
  fi
  TUNNEL_ID="$(cloudflared tunnel list --output json 2>/dev/null | json '(d.find(t => t.name === "onehub" && !t.deleted_at) || {}).id' || true)"
  if [ -z "$TUNNEL_ID" ]; then
    cloudflared tunnel create onehub
    TUNNEL_ID="$(cloudflared tunnel list --output json | json '(d.find(t => t.name === "onehub" && !t.deleted_at) || {}).id')"
  fi
  [ -n "$TUNNEL_ID" ] || die "Gagal membuat tunnel Cloudflare."
  cloudflared tunnel route dns onehub "$HOST" || warn "Rute DNS tidak dibuat (mungkin sudah ada). Lanjut."
  CONFIG="$HOME/.cloudflared/onehub.yml"
  cat > "$CONFIG" <<YML
tunnel: $TUNNEL_ID
credentials-file: $HOME/.cloudflared/$TUNNEL_ID.json
ingress:
  - hostname: $HOST
    service: http://localhost:$PORT
  - service: http_status:404
YML
  env_set TUNNEL_MODE named
  env_set TUNNEL_HOSTNAME "$HOST"
  env_set TUNNEL_CONFIG "$CONFIG"
  env_set WEBAPP_URL "https://$HOST"
  info "Tunnel 'onehub' -> https://$HOST"
else
  env_set TUNNEL_MODE quick
  # The address is filled in by scripts/tunnel.sh; drop the .env.example placeholder so the bot
  # never points Telegram's menu button at it.
  case "$(env_get WEBAPP_URL)" in *trycloudflare.com) ;; *) env_set WEBAPP_URL "" ;; esac
  info "Memakai tunnel cepat; alamatnya muncul setelah One Hub berjalan."
fi

# --- 4. Run ------------------------------------------------------------------------------------

step "5/7 Menjalankan One Hub (app, bot, tunnel, backup harian)"
# A restarted quick tunnel always gets a new address, so "changed" means "ready".
OLD_URL="$(env_get WEBAPP_URL)"
pm2 startOrReload ecosystem.config.js
pm2 save

if [ "$MODE" = "quick" ]; then
  info "Menunggu alamat dari Cloudflare..."
  for _ in $(seq 1 45); do
    NEW_URL="$(env_get WEBAPP_URL)"
    if [ -n "$NEW_URL" ] && [ "$NEW_URL" != "$OLD_URL" ]; then break; fi
    sleep 2
  done
fi
URL="$(env_get WEBAPP_URL)"

# --- 5. Autostart & sleep ------------------------------------------------------------------------

step "6/7 Menyala otomatis setelah Mac restart"
if yes_no "Aktifkan One Hub otomatis saat Mac menyala? (meminta password Mac)" y; then
  sudo env PATH="$PATH" "$(command -v pm2)" startup launchd -u "${USER:-$(id -un)}" --hp "$HOME" || warn "Gagal mengaktifkan autostart. Jalankan nanti: pm2 startup"
  pm2 save
fi

step "7/7 Mencegah Mac tidur"
info "Saat Mac tidur, One Hub tidak bisa dibuka. MacBook tetap tidur jika layarnya ditutup (kecuali pakai monitor luar + charger)."
if yes_no "Jangan tidur selama terhubung ke charger? (meminta password Mac)" y; then
  sudo pmset -c sleep 0 && info "Mac tidak tidur selama tersambung charger."
fi

# --- Done --------------------------------------------------------------------------------------

echo
bold "Selesai! 🎉"
info "Alamat One Hub : ${URL:-(belum muncul; cek: pm2 logs onehub-tunnel)}"
info "Bot Telegram   : https://t.me/$BOT_USERNAME  → tekan tombol menu \"One Hub\""
info "Data           : $(env_get DATA_FILE)"
info "Backup harian  : $HOME/OneHub-backups (30 terakhir)"
echo
info "Perintah berguna:"
info "  pm2 status                    lihat status"
info "  pm2 logs onehub               lihat log aplikasi"
info "  bash scripts/update-mac.sh    update ke versi terbaru"
info "  bash scripts/backup.sh        backup sekarang"
info "Notifikasi grup: tambahkan bot ke grup, kirim /id, isi TELEGRAM_NOTIFY_CHAT_ID di .env, lalu: pm2 restart onehub"
