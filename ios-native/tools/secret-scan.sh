#!/usr/bin/env bash
# Fails if a secret-looking token appears in ios-native/ or in a built Joylogue.app
# (plan §2.5, check G). Patterns: TWITCH_, client_secret, sb_secret_, service_role.
#
# Usage: tools/secret-scan.sh [path/to/Joylogue.app ...]
# Without arguments it also scans every Joylogue.app in DerivedData.
#
# Allowed exceptions (documentation, the function that reads its own secrets via
# Deno.env.get, tests that assert they never leak, and this script) are listed below.
set -euo pipefail
cd "$(dirname "$0")/.."

PATTERN='TWITCH_|client_secret|sb_secret_|service_role'
ALLOWED=(
  "./AGENTS.md"
  "./README.md"
  "./tools/secret-scan.sh"
  "./supabase/functions/_shared/igdb-client.ts"
  "./supabase/functions/tests/handler_test.ts"
)

found=0
is_allowed() { local file=$1; for allowed in "${ALLOWED[@]}"; do [[ "$file" == "$allowed" ]] && return 0; done; return 1; }

echo "Scanning ios-native/ sources…"
while IFS= read -r file; do
  if is_allowed "$file"; then continue; fi
  echo "  FOUND in $file:"
  grep -nE "$PATTERN" "$file" | sed -E 's/(TWITCH_[A-Z_]+|client_secret|sb_secret_|service_role).*/\1…/' | sed 's/^/    /'
  found=1
done < <(grep -rIlE "$PATTERN" . \
  --exclude-dir=.git --exclude-dir=DerivedData --exclude-dir=.build --exclude-dir=.temp \
  --exclude-dir=xcuserdata 2>/dev/null || true)

# In the allowed function file, the secrets may only be read through Deno.env.get / env(...).
if grep -nE "TWITCH_|client_secret" supabase/functions/_shared/igdb-client.ts \
  | grep -vE 'env\("TWITCH_CLIENT_(ID|SECRET)"\)|client_secret: clientSecret|^[0-9]+:\s*//' >/dev/null; then
  echo "  FOUND unexpected secret handling in supabase/functions/_shared/igdb-client.ts"
  grep -nE "TWITCH_|client_secret" supabase/functions/_shared/igdb-client.ts \
    | grep -vE 'env\("TWITCH_CLIENT_(ID|SECRET)"\)|client_secret: clientSecret|^[0-9]+:\s*//' | sed 's/^/    /'
  found=1
fi

apps=(); [[ $# -gt 0 ]] && apps=("$@")
if [[ ${#apps[@]} -eq 0 ]]; then
  while IFS= read -r app; do apps+=("$app"); done < <(
    find "$HOME/Library/Developer/Xcode/DerivedData" -maxdepth 6 -type d -name 'Joylogue.app' \
      -path '*Joylogue-*' 2>/dev/null || true)
fi
for app in ${apps[@]+"${apps[@]}"}; do
  echo "Scanning $app…"
  if grep -rIlaE "$PATTERN" "$app" >/dev/null 2>&1 || \
     find "$app" -type f -exec strings -a {} + 2>/dev/null | grep -qE "$PATTERN"; then
    echo "  FOUND a secret pattern in $app"
    found=1
  fi
done
[[ ${#apps[@]} -eq 0 ]] && echo "No built Joylogue.app found (build first to scan the product)."

if [[ $found -ne 0 ]]; then echo "Secret scan FAILED."; exit 1; fi
echo "Secret scan passed."
