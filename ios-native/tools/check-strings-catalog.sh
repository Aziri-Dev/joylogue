#!/usr/bin/env bash
# Fails if a string the compiler extracted from the app's Swift code (the build's *.stringsdata)
# is missing from Resources/Localizable.xcstrings, so code strings never ship untranslated
# (plan §4 M4). Run it after a build; check-localizations.sh then checks that every catalog key
# has German.
#
# Usage: tools/check-strings-catalog.sh [path/to/Joylogue.build]
#   Default: the most recently built Joylogue.build under ~/Library/Developer/Xcode/DerivedData
#   (any configuration and simulator), e.g. after
#   xcodebuild -project Joylogue.xcodeproj -scheme Joylogue -destination "$PRIMARY" build
set -euo pipefail
cd "$(dirname "$0")/.."

build_dir="${1:-}"
if [[ -z "$build_dir" ]]; then
  build_dir=$(ls -dt "$HOME"/Library/Developer/Xcode/DerivedData/Joylogue-*/Build/Intermediates.noindex/Joylogue.build/*/Joylogue.build 2>/dev/null | head -1 || true)
fi
[[ -n "$build_dir" && -d "$build_dir" ]] || { echo "No Joylogue.build found; build the app first or pass its path." >&2; exit 1; }

python3 -I - "$build_dir" Joylogue/Resources/Localizable.xcstrings <<'PY'
import json, pathlib, sys

build_dir, catalog_path = pathlib.Path(sys.argv[1]), sys.argv[2]
catalog = json.load(open(catalog_path, encoding="utf-8"))["strings"]

files = sorted(build_dir.rglob("*.stringsdata"))
if not files:
    print(f"No .stringsdata in {build_dir} (is SWIFT_EMIT_LOC_STRINGS on?)", file=sys.stderr)
    sys.exit(1)

extracted = {}  # key -> first "file:line" it appears at
for path in files:
    data = json.load(open(path, encoding="utf-8"))
    source = pathlib.Path(data.get("source", path.name)).name
    for entry in data.get("tables", {}).get("Localizable", []):
        line = entry.get("location", {}).get("startingLine", "?")
        extracted.setdefault(entry["key"], f"{source}:{line}")

missing = sorted(key for key in extracted if key not in catalog)
print(f"{len(extracted)} strings extracted from {len(files)} files in {build_dir}")
if missing:
    print(f"{len(missing)} code string(s) missing from {catalog_path}:")
    for key in missing:
        print(f"  - {key!r}  ({extracted[key]})")
    print("Add them to tools/locales/app-strings.json (en + de) and run node tools/import-locales.mjs.")
    sys.exit(1)
print(f"All code strings are in {catalog_path}.")
PY
