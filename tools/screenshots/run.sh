#!/usr/bin/env bash
# Regenerates every screenshot of the user manual (docs/manual/img/).
#
#   tools/screenshots/run.sh                  # export web, serve, seed, capture all, check
#   tools/screenshots/run.sh --only a,b       # capture only some screens
#   SKIP_EXPORT=1 tools/screenshots/run.sh    # reuse the existing mobile/dist
#
# Needs the dev backend running (bin/dev up -d) with the dev admin seeded
# (bin/dev exec web bin/rails db:seed). Development only: it creates the
# demo accounts manual.*@nutriforma.dev through the public API and rebuilds the
# demo coach organization with demo:seed (bin/rails demo:clear removes it).
set -euo pipefail

TOOL_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT="$(cd "$TOOL_DIR/../.." && pwd)"
MOBILE_DIR="$ROOT/mobile"
CLIENT_PORT="${SCREENSHOTS_CLIENT_PORT:-8090}"
export SCREENSHOTS_API_BASE="${SCREENSHOTS_API_BASE:-http://localhost:5002}"
export SCREENSHOTS_CLIENT_BASE="http://localhost:$CLIENT_PORT"

step() { printf '\n\033[1m▸ %s\033[0m\n' "$1"; }

step "Checking the backend at $SCREENSHOTS_API_BASE"
if [[ "$(curl -s -o /dev/null -w '%{http_code}' "$SCREENSHOTS_API_BASE/up" || true)" != "200" ]]; then
  echo "Backend not reachable. Start it with: bin/dev up -d" >&2
  exit 1
fi

step "Installing the tool dependencies"
cd "$TOOL_DIR"
[[ -d node_modules ]] || npm ci --no-audit --no-fund
npx playwright install chromium

if [[ "${SKIP_EXPORT:-0}" != "1" ]]; then
  step "Exporting the Expo web build"
  cd "$MOBILE_DIR"
  [[ -d node_modules ]] || npm ci --no-audit --no-fund
  # --clear: Metro inlines EXPO_PUBLIC_API_BASE and its cache ignores a changed value, so a
  # build exported for another backend port would be served here (login would fail).
  EXPO_PUBLIC_API_BASE="$SCREENSHOTS_API_BASE" npx expo export --platform web --clear
fi

step "Serving mobile/dist on :$CLIENT_PORT"
if curl -s -o /dev/null "$SCREENSHOTS_CLIENT_BASE"; then
  echo "Port $CLIENT_PORT is already in use. Free it or set SCREENSHOTS_CLIENT_PORT." >&2
  exit 1
fi
# Own server: `npx expo serve` answers 404 for dynamic routes (training/[id]).
node "$TOOL_DIR/serve.mjs" "$MOBILE_DIR/dist" "$CLIENT_PORT" >/tmp/nutriforma-screenshots-serve.log 2>&1 &
SERVER_PID=$!
trap 'kill "$SERVER_PID" 2>/dev/null || true' EXIT
for _ in $(seq 1 60); do
  curl -s -o /dev/null "$SCREENSHOTS_CLIENT_BASE" && break
  sleep 1
done
curl -s -o /dev/null "$SCREENSHOTS_CLIENT_BASE" || { echo "The web build did not start, see /tmp/nutriforma-screenshots-serve.log" >&2; exit 1; }

cd "$TOOL_DIR"
step "Building the demo coach organization (demo:seed)"
"$ROOT/bin/dev" exec -T web bin/rails demo:seed

step "Seeding the demo accounts"
node seed.mjs

step "Capturing"
node capture.mjs "$@"

step "Checking the manual"
node check-manual.mjs
