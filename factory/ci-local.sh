#!/usr/bin/env bash
# Local CI gate — runs on this machine the same checks as .github/workflows/
# (backend, mobile, manual, e2e), so merging does not depend on GitHub Actions
# (owner decision 2026-12-18). Run from the repository root, on the branch to
# check, with the dev stack up (bin/dev up -d).
#
# Usage: factory/ci-local.sh [output-dir]
#   Exit 0 when every check that applies to the diff passes.
#   Writes <output-dir>/summary.txt (one line per check) and one log per check.
#
# Like the workflows' path filters, a check runs only if the branch touches its
# paths (diff against origin/develop). CI_LOCAL_ALL=1 runs everything;
# CI_LOCAL_ONLY=<regex> runs only the checks whose name matches.
set -uo pipefail

OUT=${1:-.factory/ci-local/$(date +%Y%m%d-%H%M%S)}
mkdir -p "$OUT"
OUT=$(cd "$OUT" && pwd)
SUMMARY="$OUT/summary.txt"
: > "$SUMMARY"
DEV=(docker compose -f docker-compose.yml -f docker-compose.dev.yml)
E2E_PORT=5003
E2E_NAME=nutriforma-ci-e2e
FAILED=0

git fetch -q origin develop 2>/dev/null || true
CHANGED=$(git diff --name-only origin/develop...HEAD 2>/dev/null)
touches() { [ "${CI_LOCAL_ALL:-}" = 1 ] && return 0; printf '%s\n' "$CHANGED" | grep -qE "$1"; }

# check <name> <command…> — runs one check, logs it, records pass/fail.
check() {
  local name=$1 log="$OUT/$1.log" start=$SECONDS
  shift
  [ -n "${CI_LOCAL_ONLY:-}" ] && ! [[ $name =~ $CI_LOCAL_ONLY ]] && return 0
  printf '[ci-local %s] %s…\n' "$(date +%H:%M:%S)" "$name"
  if "$@" > "$log" 2>&1; then
    printf 'pass  %-22s %4ss\n' "$name" $((SECONDS - start)) >> "$SUMMARY"
  else
    printf 'FAIL  %-22s %4ss  (%s)\n' "$name" $((SECONDS - start)) "$log" >> "$SUMMARY"
    FAILED=1
  fi
}

retry() { local n=0; until "$@"; do n=$((n + 1)); [ $n -ge 3 ] && return 1; sleep 20; done; }

backend_lint() {
  "${DEV[@]}" exec -T web bundle exec rubocop --no-server &&
    "${DEV[@]}" exec -T web bundle exec brakeman --no-pager -q &&
    retry "${DEV[@]}" exec -T web bundle exec bundle-audit check --update
}
backend_rspec() {
  "${DEV[@]}" exec -T -e RAILS_ENV=test web bash -c \
    "bin/rails db:prepare && bin/rails tailwindcss:build && bundle exec rspec"
}
mobile_checks() { (cd mobile && npm ci --no-audit --no-fund && npm run typecheck && npm run lint); }
mobile_jest() { (cd mobile && npm run test:ci); }
manual_checks() { (cd tools/screenshots && npm ci --no-audit --no-fund && npm test && node check-manual.mjs); }

# E2E against a throwaway Rails server on :5003 with its own database
# (nutriforma_e2e), so the suite's e2e.* accounts never land in development.
e2e() {
  docker rm -f "$E2E_NAME" >/dev/null 2>&1
  "${DEV[@]}" run -d --no-deps --name "$E2E_NAME" -p "$E2E_PORT:$E2E_PORT" \
    -e DATABASE_NAME=nutriforma_e2e -e APP_WEB_URL=http://localhost:8091 web \
    bash -c "rm -f tmp/pids/e2e.pid && bin/rails db:prepare && bin/rails catalog:seed && bin/rails tailwindcss:build && bin/rails server -p $E2E_PORT -b 0.0.0.0 -P tmp/pids/e2e.pid" \
    || return 1
  local ok=1 i
  for i in $(seq 1 120); do curl -sf "http://localhost:$E2E_PORT/up" >/dev/null && { ok=0; break; }; sleep 2; done
  if [ $ok -ne 0 ]; then docker logs "$E2E_NAME" 2>&1 | tail -50; docker rm -f "$E2E_NAME" >/dev/null 2>&1; return 1; fi
  local rc=0
  (cd mobile && npm ci --no-audit --no-fund && EXPO_PUBLIC_API_BASE=http://localhost:$E2E_PORT npx expo export --platform web --clear &&
      grep -rqs "localhost:$E2E_PORT" dist/_expo/static/js/web/) &&
    (cd tools/e2e && npm ci --no-audit --no-fund && npx playwright install chromium &&
      E2E_API_BASE=http://localhost:$E2E_PORT \
      E2E_RAILS_RUNNER="docker exec -i -e APP_WEB_URL=http://localhost:8091 $E2E_NAME bin/rails runner" \
      npm test) || rc=1
  [ $rc -ne 0 ] && docker logs "$E2E_NAME" 2>&1 | tail -80
  docker rm -f "$E2E_NAME" >/dev/null 2>&1
  return $rc
}

touches '^backend/' && check backend-lint backend_lint
touches '^backend/' && check backend-rspec backend_rspec
touches '^mobile/' && check mobile-typecheck-lint mobile_checks
touches '^mobile/' && check mobile-jest mobile_jest
touches '^(docs/manual/|tools/screenshots/)' && check manual manual_checks
touches '^(backend/|mobile/|tools/e2e/|tools/screenshots/serve\.mjs|tools/screenshots/lib/)' && check e2e e2e

[ -s "$SUMMARY" ] || echo "pass  (no checks apply to this diff)" >> "$SUMMARY"
cat "$SUMMARY"
exit $FAILED
