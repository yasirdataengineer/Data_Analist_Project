#!/usr/bin/env bash
# Gives One Hub a public HTTPS address through Cloudflare Tunnel (run by pm2 as "onehub-tunnel").
#
# TUNNEL_MODE=quick  (default) free *.trycloudflare.com address that changes on every start; when it
#                    changes, WEBAPP_URL in .env is updated and the bot restarted so Telegram's menu
#                    button points at the new address.
# TUNNEL_MODE=named  your own domain via a named tunnel (TUNNEL_CONFIG=~/.cloudflared/onehub.yml),
#                    set up by scripts/setup-mac.sh; the address never changes.
set -uo pipefail
cd "$(dirname "$0")/.." || exit 1

env_get() { node scripts/get-env.js "$1" .env; }

MODE="$(env_get TUNNEL_MODE)"; MODE="${MODE:-quick}"
PORT="$(env_get PORT)"; PORT="${PORT:-3000}"
CLOUDFLARED="$(command -v cloudflared || true)"
if [ -z "$CLOUDFLARED" ]; then
  echo "cloudflared not found. Install it with: brew install cloudflared" >&2
  exit 1
fi

if [ "$MODE" = "named" ]; then
  CONFIG="$(env_get TUNNEL_CONFIG)"
  CONFIG="${CONFIG/#\~/$HOME}"
  exec "$CLOUDFLARED" tunnel --no-autoupdate --config "$CONFIG" run
fi

# Quick tunnel: watch the log for the assigned address.
"$CLOUDFLARED" tunnel --no-autoupdate --url "http://localhost:$PORT" 2>&1 | while IFS= read -r line; do
  echo "$line"
  url="$(printf '%s' "$line" | grep -Eo 'https://[a-z0-9-]+\.trycloudflare\.com' | head -n 1)"
  if [ -n "$url" ] && [ "$url" != "$(env_get WEBAPP_URL)" ]; then
    node scripts/set-env.js WEBAPP_URL "$url" .env
    echo "[onehub] WEBAPP_URL -> $url"
    if command -v pm2 >/dev/null 2>&1; then pm2 restart onehub-bot >/dev/null 2>&1 && echo "[onehub] bot restarted with the new address"; fi
  fi
done
