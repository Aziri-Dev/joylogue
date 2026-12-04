#!/usr/bin/env bash
# Smoke test + negative checks for the deployed IGDB proxy functions.
# Usage: tools/smoke-proxy.sh [igdb-dev|igdb ...]   (default: both)
# Only the public anon/publishable key is fetched, into a variable; it is never printed.
set -euo pipefail
cd "$(dirname "$0")/.."   # run supabase from ios-native/ so .temp stays inside it

PROJECT_REF="zbbmxypfrlbgfegekrrp"
BASE="https://${PROJECT_REF}.supabase.co/functions/v1"
FUNCTIONS=("$@")
[[ ${#FUNCTIONS[@]} -eq 0 ]] && FUNCTIONS=(igdb-dev igdb)

ANON=$(supabase projects api-keys --project-ref "$PROJECT_REF" -o json 2>/dev/null \
  | jq -r '[.[] | select(.name=="anon" or .type=="publishable")][0].api_key')
[[ -n "$ANON" && "$ANON" != "null" ]] || { echo "Could not read the public key" >&2; exit 1; }

failures=0
expect() { # label expected actual
  if [[ "$2" == "$3" ]]; then echo "  ok   $1 → $3"; else echo "  FAIL $1 → $3 (expected $2)"; failures=$((failures + 1)); fi
}
status() { curl -s -o /dev/null -w '%{http_code}' "$@"; }

for fn in "${FUNCTIONS[@]}"; do
  echo "== $fn"
  body=$(curl -sS "$BASE/$fn/search?q=hades&limit=3" -H "apikey: $ANON" -H "Authorization: Bearer $ANON")
  echo "$body" | jq -c '.games[] | {id, name, releaseDate}'
  expect "search returns games" "true" "$(echo "$body" | jq '(.games | length) > 0')"
  expect "empty q" 400 "$(status "$BASE/$fn/search?q=" -H "apikey: $ANON" -H "Authorization: Bearer $ANON")"
  expect "unknown path" 404 "$(status "$BASE/$fn/raw" -H "apikey: $ANON" -H "Authorization: Bearer $ANON")"
  expect "POST" 405 "$(status -X POST "$BASE/$fn/search?q=hades" -H "apikey: $ANON" -H "Authorization: Bearer $ANON" -d 'fields *;')"
  expect "missing apikey" 401 "$(status "$BASE/$fn/search?q=hades")"
  expect "Bearer without apikey header" 401 "$(status "$BASE/$fn/search?q=hades" -H "Authorization: Bearer $ANON")"
done

[[ $failures -eq 0 ]] && echo "All proxy checks passed." || { echo "$failures check(s) failed."; exit 1; }
