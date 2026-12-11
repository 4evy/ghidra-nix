#!/usr/bin/env nix-shell
#! nix-shell -i python3.15 -p python315 nix

import json
import re
import subprocess
import sys
from pathlib import Path

aosp_tag = sys.argv[1]
manifest = Path("pkgs/tools/apktool/aapt/sources.json")
specs = json.loads(manifest.read_text())
for spec in specs.values():
    spec["url"] = re.sub(
        r"(?<=/refs/tags/)[^/]+?(?=/|\.tar\.gz$)", aosp_tag, spec["url"]
    )
    spec["hash"] = json.loads(
        subprocess.check_output(
            ["nix", "store", "prefetch-file", "--unpack", "--json", spec["url"]],
            text=True,
        )
    )["hash"]
manifest.write_text(json.dumps(specs, indent=2) + "\n")
