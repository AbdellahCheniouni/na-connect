#!/usr/bin/env python3
"""Apply the NA Connect identity to a RustDesk source tree.

Every edit is an exact-count replacement: if upstream changes and a pattern no
longer matches exactly the expected number of times, the script stops with an
error instead of silently producing a half-branded build.

Usage (from the project root):  python3 tools/apply_branding.py
"""
import os
import sys

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), ".."))
APP_NAME = "NA-Connect"  # letters, digits, "-" and "_" only (RustDesk installer rule)
DISPLAY = "NA Connect"
DESIGNER = "Abdellah Cheniouni"  # shown in file properties; the UI uses kNaDesigner in flutter/lib/consts.dart
ACCENT = "D01B2A"  # brand red: white text on it is 5.4:1 (WCAG AA)

EDITS = [
    # (file, old, new, expected_count)
    (
        "libs/hbb_common/src/config.rs",
        'pub static ref APP_NAME: RwLock<String> = RwLock::new("RustDesk".to_owned());',
        f'pub static ref APP_NAME: RwLock<String> = RwLock::new("{APP_NAME}".to_owned());',
        1,
    ),
    # Windows file properties (flutter runner)
    (
        "flutter/windows/runner/Runner.rc",
        'VALUE "CompanyName", "Purslane Tech Pte. Ltd." "\\0"',
        f'VALUE "CompanyName", "{DISPLAY}" "\\0"',
        1,
    ),
    (
        "flutter/windows/runner/Runner.rc",
        'VALUE "FileDescription", "RustDesk Remote Desktop" "\\0"',
        f'VALUE "FileDescription", "{DISPLAY} Remote Desktop" "\\0"',
        1,
    ),
    (
        "flutter/windows/runner/Runner.rc",
        'VALUE "LegalCopyright", "Copyright © 2026 Purslane Tech Pte. Ltd. All rights reserved." "\\0"',
        f'VALUE "LegalCopyright", "Designed by {DESIGNER}. Based on RustDesk (AGPL-3.0)." "\\0"',
        1,
    ),
    (
        "flutter/windows/runner/Runner.rc",
        'VALUE "ProductName", "RustDesk" "\\0"',
        f'VALUE "ProductName", "{DISPLAY}" "\\0"',
        1,
    ),
    # Windows file properties (core exe/dll)
    (
        "Cargo.toml",
        'LegalCopyright = "Copyright © 2026 Purslane Tech Pte. Ltd. All rights reserved."',
        f'LegalCopyright = "Designed by {DESIGNER}. Based on RustDesk (AGPL-3.0)."',
        1,
    ),
    ("Cargo.toml", 'ProductName = "RustDesk"', f'ProductName = "{DISPLAY}"', 1),
    (
        "Cargo.toml",
        'FileDescription = "RustDesk Remote Desktop"',
        f'FileDescription = "{DISPLAY} Remote Desktop"',
        1,
    ),
    # File properties of the self-extracting packer (the exe people download)
    (
        "libs/portable/Cargo.toml",
        'LegalCopyright = "Copyright © 2026 Purslane Tech Pte. Ltd. All rights reserved."',
        f'LegalCopyright = "Designed by {DESIGNER}. Based on RustDesk (AGPL-3.0)."',
        1,
    ),
    ("libs/portable/Cargo.toml", 'ProductName = "RustDesk"', f'ProductName = "{DISPLAY}"', 1),
    ("libs/portable/Cargo.toml", 'OriginalFilename = "rustdesk.exe"', f'OriginalFilename = "{APP_NAME}.exe"', 1),
    ("libs/portable/Cargo.toml", 'FileDescription = "RustDesk Remote Desktop"', f'FileDescription = "{DISPLAY} Remote Desktop"', 1),
    # Title text in the desktop tab bar was a hard-coded literal
    (
        "flutter/lib/desktop/widgets/tabbar_widget.dart",
        'child: const Text(\n                              "RustDesk",\n'
        "                              style: TextStyle(fontSize: 13),\n",
        "child: Text(\n                              bind.mainGetAppNameSync(),\n"
        "                              style: const TextStyle(fontSize: 13),\n",
        1,
    ),
    # Colour theme: blue -> brand red
    ("flutter/lib/common.dart", "Color(0xFF0071FF)", f"Color(0xFF{ACCENT})", 1),
    ("flutter/lib/common.dart", "Color(0x770071FF)", f"Color(0x77{ACCENT})", 1),
    ("flutter/lib/common.dart", "Color(0xAA0071FF)", f"Color(0xAA{ACCENT})", 1),
    ("flutter/lib/common.dart", "Color(0xFF2C8CFF)", f"Color(0xFF{ACCENT})", 2),
]


def main():
    sentinel = os.path.join(ROOT, ".na-connect-branded")
    if os.path.exists(sentinel):
        print("already branded (delete .na-connect-branded to force); nothing to do")
        return 0
    cache = {}
    for rel, old, new, expected in EDITS:
        path = os.path.join(ROOT, rel)
        text = cache.get(path)
        if text is None:
            with open(path, encoding="utf-8", newline="") as f:
                text = f.read()
        n = text.count(old)
        if n != expected:
            sys.exit(f"ERROR {rel}: expected {expected} match(es), found {n} for:\n  {old[:90]!r}")
        cache[path] = text.replace(old, new)
    for path, text in cache.items():
        with open(path, "w", encoding="utf-8", newline="") as f:
            f.write(text)
    open(sentinel, "w").write("ok\n")
    print(f"branding applied: {len(EDITS)} edits in {len(cache)} files")
    return 0


if __name__ == "__main__":
    sys.exit(main())
