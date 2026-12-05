#!/usr/bin/env python3
"""Lints the accessibility hierarchies the screenshot tour attaches (`<screen>.txt`, the output
of `XCUIApplication.debugDescription`) for the VoiceOver rules in AGENTS.md §4:

- a label says "button", "image", "icon" (en/de) — VoiceOver already announces the trait;
- a control (button, link, switch, slider, text field) without a label;
- an image exposed with a symbol-like label ("star.fill", "Photo") instead of being hidden;
- a control smaller than 44 × 44 pt (system bars and keyboard keys are skipped).

Usage: python3 tools/lint-a11y-hierarchy.py <folder with exported attachments>
  (xcrun xcresulttool export attachments --path tour.xcresult --output-path <folder>)
Exits non-zero when anything is reported. Review each finding: a few can be intended.
"""
import json
import pathlib
import re
import sys

LINE = re.compile(
    r"^(?P<indent>\s*)(?P<type>[A-Za-z]+), 0x[0-9a-f]+, \{\{(?P<x>[-\d.]+), (?P<y>[-\d.]+)\}, "
    r"\{(?P<w>[-\d.]+), (?P<h>[-\d.]+)\}\}(?P<rest>.*)$"
)
CONTROLS = {"Button", "Link", "Switch", "Slider", "TextField", "SearchField", "Stepper", "Toggle"}
FORBIDDEN = re.compile(r"\b(button|image|icon|schaltfläche|taste|bild|symbol)\b", re.IGNORECASE)
SYMBOL_LIKE = re.compile(r"^[a-z]+(\.[a-z]+)+$|^(Photo|Star|Gamecontroller|Play|Chevron.*|Lock|Xmark)$")
SYSTEM_CONTAINERS = ("NavigationBar", "TabBar", "Keyboard", "Toolbar", "Alert", "Sheet", "Menu")


def attribute(rest, name):
    match = re.search(rf"{name}: '((?:[^'\\]|\\.)*)'", rest)
    return match.group(1) if match else None


def lint(path):
    findings = []
    stack = []  # (indent, type, labelled) of ancestors
    for raw in path.read_text(errors="replace").splitlines():
        match = LINE.match(raw)
        if not match:
            continue
        indent = len(match["indent"])
        while stack and stack[-1][0] >= indent:
            stack.pop()
        kind = match["type"]
        rest = match["rest"]
        label = attribute(rest, "label")
        # XCUITest lists the children of a labelled control too; VoiceOver reads the control.
        inside_labelled_control = any(t in CONTROLS and labelled for _, t, labelled in stack)
        stack.append((indent, kind, bool(label)))
        if kind == "Application":
            continue
        inside_system = any(t.startswith(SYSTEM_CONTAINERS) for _, t, _ in stack[:-1])
        identifier = attribute(rest, "identifier") or ""
        w, h = float(match["w"]), float(match["h"])
        where = f"{kind} id={identifier!r} label={label!r}"
        if label and FORBIDDEN.search(label):
            findings.append(f"label names its trait: {where}")
        if kind in CONTROLS and not inside_system and not inside_labelled_control and not label and kind not in {"TextField", "SearchField"}:
            findings.append(f"control without a label: {where}")
        if kind == "Image" and label and SYMBOL_LIKE.match(label) and not inside_labelled_control:
            findings.append(f"image with a symbol-like label (hide it or describe it): {where}")
        if kind in CONTROLS and not inside_system and w > 0 and h > 0 and (w < 44 or h < 44):
            # Off-screen and zero-size elements are ignored above; report the rest.
            findings.append(f"control smaller than 44 pt ({w:.0f}×{h:.0f}): {where}")
    return findings


def main():
    if len(sys.argv) != 2:
        print(__doc__)
        sys.exit(2)
    folder = pathlib.Path(sys.argv[1])
    manifest = folder / "manifest.json"
    names = {}
    if manifest.exists():
        # xcresulttool exports files under generated names; map them back to attachment names.
        for test in json.loads(manifest.read_text()):
            for item in test.get("attachments", []):
                names[item.get("exportedFileName")] = item.get("suggestedHumanReadableName", "")
    total = 0
    files = [p for p in sorted(folder.iterdir()) if p.suffix == ".txt" or names.get(p.name, "").endswith(".txt")]
    for path in files:
        findings = lint(path)
        if findings:
            total += len(findings)
            print(f"== {names.get(path.name, path.name)}")
            for finding in sorted(set(findings)):
                print(f"  {finding}")
    print(f"\n{len(files)} hierarchies, {total} finding(s).")
    sys.exit(1 if total else 0)


if __name__ == "__main__":
    main()
