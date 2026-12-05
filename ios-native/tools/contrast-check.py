#!/usr/bin/env python3
"""WCAG 2.x contrast check for the Joylogue color tokens (plan §3.1).

Reproduces every ratio in the plan's table and its findings, and verifies that the color sets in
Joylogue/Resources/Assets.xcassets/Colors hold exactly the plan's values. Exits non-zero on any
mismatch or on a ratio below its threshold (4.5:1 text, 3:1 non-text).

Usage: python3 tools/contrast-check.py
"""
import json
import pathlib
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
COLORS = ROOT / "Joylogue" / "Resources" / "Assets.xcassets" / "Colors"
TOLERANCE = 0.051  # the plan rounds to one decimal

# Token values from plan §3.1: (light/"Any", dark). "white 62%" = white at 62% alpha.
TOKENS = {
    "background": ("#F5F3EF", "#121212"),
    "surface": ("#FFFFFF", "#1E1E1E"),
    "surfaceElevated": ("#ECE9E3", "#2A2A2A"),
    "textPrimary": ("#141414", "#F5F5F5"),
    "textSecondary": ("#595650", "white 62%"),
    "textTertiary": ("#66625B", "white 55%"),
    "success": ("#00695C", "#64FFDA"),
    "warning": ("#8A5300", "#F4B860"),
    "danger": ("#B3261E", "#FF7272"),
    "accent": ("#5B36C2", "#B388FF"),
    "controlBorder": ("#858077", "white 40%"),
    "hairline": ("#C9C4BB", "white 12%"),
    "primaryButtonBackground": ("#141414", "#FFFFFF"),
    "primaryButtonForeground": ("#FFFFFF", "#121212"),
    "coverScrim": ("black 55%", "black 55%"),
}

# Expected ratios from the plan: token -> {mode: (vs background, vs surface, vs elevated)}.
TEXT_EXPECTED = {
    "textPrimary": {"dark": (17.2, 15.3, 13.2), "light": (16.6, 18.4, 15.2)},
    "textSecondary": {"dark": (7.6, 7.1, 6.5), "light": (6.6, 7.3, 6.0)},
    "textTertiary": {"dark": (6.2, 5.9, 5.4), "light": (5.5, 6.1, 5.0)},
    "success": {"dark": (15.0, 13.4, 11.5), "light": (6.0, 6.6, 5.5)},
    "warning": {"dark": (10.6, 9.4, 8.1), "light": (5.7, 6.3, 5.2)},
    "danger": {"dark": (7.1, 6.3, 5.4), "light": (5.9, 6.5, 5.4)},
    "accent": {"dark": (7.0, 6.3, 5.4), "light": (6.9, 7.6, 6.3)},
}


def parse(spec):
    """'#RRGGBB' or 'white 62%' / 'black 55%' -> (r, g, b, a) with channels 0…1."""
    if spec.startswith("#"):
        return tuple(int(spec[i : i + 2], 16) / 255 for i in (1, 3, 5)) + (1.0,)
    name, percent = spec.split()
    value = 1.0 if name == "white" else 0.0
    return (value, value, value, int(percent.rstrip("%")) / 100)


def over(top, bottom):
    """Alpha-composite `top` over an opaque `bottom`."""
    alpha = top[3]
    return tuple(top[i] * alpha + bottom[i] * (1 - alpha) for i in range(3)) + (1.0,)


def luminance(color):
    def channel(c):
        return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4

    r, g, b = (channel(c) for c in color[:3])
    return 0.2126 * r + 0.7152 * g + 0.0722 * b


def contrast(foreground, background):
    fg = over(foreground, background) if foreground[3] < 1 else foreground
    lighter, darker = sorted((luminance(fg), luminance(background)), reverse=True)
    return (lighter + 0.05) / (darker + 0.05)


def token(name, mode):
    return parse(TOKENS[name][0 if mode == "light" else 1])


failures = []


def check(label, actual, expected=None, minimum=None):
    status = "ok"
    if expected is not None and abs(actual - expected) > TOLERANCE:
        status = f"MISMATCH (plan {expected})"
    if minimum is not None and actual < minimum:
        status = f"FAIL (< {minimum})"
    if status != "ok":
        failures.append(label)
    shown = f"{actual:5.2f}" + (f"  plan {expected:>5}" if expected is not None else "")
    print(f"  {label:<58} {shown}  {status}")


print("Text tokens (≥ 4.5:1) on background / surface / surfaceElevated")
for mode in ("dark", "light"):
    for name, expected in TEXT_EXPECTED.items():
        for bg_name, value in zip(("background", "surface", "surfaceElevated"), expected[mode]):
            ratio = contrast(token(name, mode), token(bg_name, mode))
            check(f"{mode:<5} {name} on {bg_name}", ratio, value, 4.5)

print("Primary button")
check("dark  #121212 on white pill", contrast(token("primaryButtonForeground", "dark"),
      token("primaryButtonBackground", "dark")), 18.7, 4.5)
check("light white on #141414", contrast(token("primaryButtonForeground", "light"),
      token("primaryButtonBackground", "light")), 18.4, 4.5)

print("Non-text (≥ 3:1)")
check("dark  controlBorder (white 40%) on background", contrast(token("controlBorder", "dark"),
      token("background", "dark")), 3.8, 3.0)
check("light controlBorder (#858077) on background", contrast(token("controlBorder", "light"),
      token("background", "light")), 3.5, 3.0)

print("Findings")
white45 = parse("white 45%")
check("1. white 45% on surface (fails, so 55% is the minimum)",
      contrast(white45, token("surface", "dark")), 4.41)
check("1. white 45% on surfaceElevated", contrast(white45, token("surfaceElevated", "dark")), 4.15)
check("2. #6E6A63 on light surfaceElevated (fails)",
      contrast(parse("#6E6A63"), token("surfaceElevated", "light")), 4.44)
white = parse("#FFFFFF")
cover = parse("#FFFFFF")
check("4. white text over 55% black scrim on a white cover",
      contrast(white, over(parse("black 55%"), cover)), 4.76, 4.5)
check("4. white text over 45% black scrim on a white cover (fails)",
      contrast(white, over(parse("black 45%"), cover)), 3.35)

print("Asset catalog matches the plan")
asset_names = {
    name: "JL" + name[0].upper() + name[1:] for name in TOKENS
}


def asset_spec(component):
    rgba = [int(component[k], 16) if str(component[k]).startswith("0x") else float(component[k]) * 255
            for k in ("red", "green", "blue")]
    return tuple(round(c) / 255 for c in rgba) + (round(float(component["alpha"]), 3),)


def variant(colors, appearances):
    """The components of the color whose appearances are exactly `appearances`."""
    for c in colors:
        if {(a["appearance"], a["value"]) for a in c.get("appearances", [])} == appearances:
            return c["color"]["components"]
    return None


for name, (light, dark) in TOKENS.items():
    path = COLORS / f"{asset_names[name]}.colorset" / "Contents.json"
    if not path.exists():
        failures.append(f"missing {path.name}")
        print(f"  {asset_names[name]:<58} MISSING")
        continue
    colors = json.loads(path.read_text())["colors"]
    any_color = variant(colors, set())
    dark_color = variant(colors, {("luminosity", "dark")})
    ok = all(
        abs(a - b) < 0.002
        for actual, expected in ((asset_spec(any_color), parse(light)), (asset_spec(dark_color), parse(dark)))
        for a, b in zip(actual, expected)
    )
    if not ok:
        failures.append(asset_names[name])
    print(f"  {asset_names[name]:<58} {'ok' if ok else 'MISMATCH'}")

# Increase Contrast (M4): secondary and tertiary text become textPrimary (plan §3.1, finding 5),
# control borders and hairlines get stronger. Text must reach 7:1 (WCAG AAA), borders 4.5:1.
HIGH_CONTRAST = {
    "textSecondary": ("#141414", "#F5F5F5", 7.0),
    "textTertiary": ("#141414", "#F5F5F5", 7.0),
    "controlBorder": ("#5F5B54", "white 62%", 4.5),
    "hairline": ("#8F897F", "white 30%", None),
}
print("Increase Contrast variants (text ≥ 7:1, control borders ≥ 4.5:1)")
for name, (light, dark, minimum) in HIGH_CONTRAST.items():
    path = COLORS / f"{asset_names[name]}.colorset" / "Contents.json"
    colors = json.loads(path.read_text())["colors"]
    pairs = (
        ("light", variant(colors, {("contrast", "high")}), light),
        ("dark", variant(colors, {("luminosity", "dark"), ("contrast", "high")}), dark),
    )
    for mode, component, expected in pairs:
        label = f"{mode:<5} {name} (high contrast)"
        if component is None or any(abs(a - b) >= 0.002 for a, b in zip(asset_spec(component), parse(expected))):
            failures.append(label)
            print(f"  {label:<58} MISSING OR MISMATCH")
            continue
        if minimum is None:
            print(f"  {label:<58} ok (decorative)")
            continue
        for bg_name in ("background", "surface", "surfaceElevated"):
            check(f"{label} on {bg_name}", contrast(parse(expected), token(bg_name, mode)), minimum=minimum)

if failures:
    print(f"\n{len(failures)} problem(s): {', '.join(failures)}")
    sys.exit(1)
print("\nAll contrast ratios match plan §3.1.")
