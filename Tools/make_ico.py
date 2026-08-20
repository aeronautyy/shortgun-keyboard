#!/usr/bin/env python3
"""
Builds the Windows .ico from the macOS app icon renders.

    python3 Tools/make_ico.py

Both platforms therefore show the same mark, generated from one source.
Requires Pillow (`pip install Pillow`).

Author: Adeel Ahsan — https://aeronautyy.com
"""

import os
import sys

try:
    from PIL import Image
except ImportError:
    sys.exit("Pillow is required: pip install Pillow")

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SOURCE = os.path.join(
    ROOT, "ShotGunKeyboard", "Resources", "Assets.xcassets",
    "AppIcon.appiconset", "icon_512x512@2x.png")
OUTPUT = os.path.join(
    ROOT, "Windows", "ShotGunKeyboard.Windows", "Resources", "app.ico")

# 16 and 32 are what the notification area actually uses; the larger entries
# cover Explorer, the taskbar and the Alt-Tab switcher.
SIZES = [16, 24, 32, 48, 64, 128, 256]


def main():
    if not os.path.exists(SOURCE):
        sys.exit("Missing %s — run: swift Tools/make_icon.swift" % SOURCE)

    master = Image.open(SOURCE).convert("RGBA")
    os.makedirs(os.path.dirname(OUTPUT), exist_ok=True)

    # Pillow rescales for each requested size using a high quality filter.
    master.save(OUTPUT, format="ICO",
                sizes=[(s, s) for s in SIZES])

    print("Wrote %s (%.1f KB, sizes: %s)"
          % (os.path.relpath(OUTPUT, ROOT),
             os.path.getsize(OUTPUT) / 1024.0,
             ", ".join(str(s) for s in SIZES)))


if __name__ == "__main__":
    main()
