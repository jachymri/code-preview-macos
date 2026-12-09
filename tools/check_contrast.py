#!/usr/bin/env python3
"""Checks every text colour in preview.css against its background (WCAG 2.x).
Exits non-zero if any falls below 4.5:1.   python3 tools/check_contrast.py"""
import pathlib, re, sys

css = (pathlib.Path(__file__).resolve().parent.parent / "Shared/Resources/preview.css").read_text()
TEXT = "text gutter keyword string number comment doc type other-type function other-function variable meta attribute added removed".split()


def lum(hex_):
    r, g, b = (int(hex_[i:i + 2], 16) / 255 for i in (1, 3, 5))
    f = lambda c: c / 12.92 if c <= 0.03928 else ((c + 0.055) / 1.055) ** 2.4
    return 0.2126 * f(r) + 0.7152 * f(g) + 0.0722 * f(b)


def ratio(a, b):
    la, lb = sorted((lum(a), lum(b)), reverse=True)
    return (la + 0.05) / (lb + 0.05)


failed = False
blocks = {"light": re.search(r":root \{(.*?)\}", css, re.S).group(1),
          "dark": re.search(r":root\.dark \{(.*?)\}", css, re.S).group(1)}
for name, block in blocks.items():
    vars_ = dict(re.findall(r"--([\w-]+):\s*(#[0-9a-fA-F]{6})", block))
    print(f"{name} (bg {vars_['bg']})")
    for t in TEXT:
        r = ratio(vars_[t], vars_["bg"])
        failed |= r < 4.5
        print(f"  {t:15} {vars_[t]}  {r:4.1f}:1{'  FAIL' if r < 4.5 else ''}")
sys.exit(1 if failed else 0)
