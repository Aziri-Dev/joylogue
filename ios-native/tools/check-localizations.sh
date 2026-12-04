#!/usr/bin/env bash
# Fails if any String Catalog key lacks a translated German value (plan §5, check H).
# Usage: tools/check-localizations.sh [catalog.xcstrings ...]
set -euo pipefail
cd "$(dirname "$0")/.."

catalogs=("$@")
[[ ${#catalogs[@]} -eq 0 ]] && catalogs=(Joylogue/Resources/Localizable.xcstrings Joylogue/Resources/InfoPlist/*/InfoPlist.xcstrings)

python3 -I - "${catalogs[@]}" <<'PY'
import json, sys

def units(node):
    """Yield every stringUnit inside a localization (plain, plural or device variations)."""
    if not isinstance(node, dict):
        return
    if "stringUnit" in node:
        yield node["stringUnit"]
    for variation in node.get("variations", {}).values():
        for case in variation.values():
            yield from units(case)
    for substitution in node.get("substitutions", {}).values():
        yield from units(substitution)

failed = 0
for path in sys.argv[1:]:
    strings = json.load(open(path, encoding="utf-8"))["strings"]
    missing = []
    for key, entry in strings.items():
        if entry.get("shouldTranslate") is False:
            continue
        de = entry.get("localizations", {}).get("de")
        found = list(units(de)) if de else []
        if not found or any(u.get("state") != "translated" or not u.get("value") for u in found):
            missing.append(key)
    if missing:
        failed += len(missing)
        print(f"{path}: {len(missing)} key(s) without German:")
        for key in sorted(missing):
            print(f"  - {key!r}")
    else:
        print(f"{path}: all {len(strings)} keys have German.")
sys.exit(1 if failed else 0)
PY
