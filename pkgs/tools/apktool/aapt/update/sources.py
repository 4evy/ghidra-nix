#!/usr/bin/env nix-shell
#! nix-shell -i python3.15 -p python315 nix nix-update

import json
import re
import subprocess
import sys
from pathlib import Path

version = subprocess.check_output(
    ["nix", "eval", "--raw", "path:.#apktool-source.aapt2Source.version"],
    text=True,
).strip()
manifest = Path("pkgs/tools/apktool/aapt/sources.json")
specs = json.loads(manifest.read_text())
for spec in specs.values():
    spec["url"] = re.sub(
        r"platform-tools-\d+\.\d+\.\d+", f"platform-tools-{version}", spec["url"]
    )
manifest.write_text(json.dumps(specs, indent=2) + "\n")
for name in specs:
    # Quoting preserves nested AOSP subtree names containing slashes
    attribute = "apktool-source.aapt2Source.sources." + json.dumps(name)
    subprocess.run(
        [
            sys.argv[1],
            "--flake",
            "--version=skip",
            "--no-src",
            "--override-filename",
            str(manifest),
            attribute,
        ],
        check=True,
    )
