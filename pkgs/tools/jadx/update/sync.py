#!/usr/bin/env nix-shell
#! nix-shell -i python3.15 -p python315 nix nix-update git

import re
import subprocess
import sys
from pathlib import Path

updater = sys.argv[1]
source = Path(
    subprocess.check_output(
        [
            "nix",
            "build",
            "--no-link",
            "--print-out-paths",
            "path:.#jadx-headless-mcp.src",
        ],
        text=True,
    ).strip()
)
version = re.search(
    r'val jadxVersion = "([^"]+)"', (source / "build.gradle.kts").read_text()
)[1]
package = Path("pkgs/tools/jadx/package.nix")
current = package.read_text()
old_version = re.search(r'env.JADX_VERSION = "([^"]+)";', current)[1]
revision = re.search(r'engineRevision = "([^"]+)";', current)[1]
if version != old_version:
    refs = subprocess.check_output(
        [
            "git",
            "ls-remote",
            "https://github.com/skylot/jadx.git",
            f"refs/tags/v{version}",
            f"refs/tags/v{version}^{{}}",
        ],
        text=True,
    ).splitlines()
    if not refs:
        raise RuntimeError(f"No JADX engine source tag for {version}")
    revision = refs[-1].split()[0]
text = re.sub(
    r'engineRevision = "[^"]+";', f'engineRevision = "{revision}";', package.read_text()
)
text = re.sub(r'env.JADX_VERSION = "[^"]+";', f'env.JADX_VERSION = "{version}";', text)
package.write_text(text)
# Refresh engine source before Gradle records the composite build's dependencies
for attribute in ("jadx-headless-mcp.engineSource", "jadx-headless-mcp"):
    subprocess.run(
        [
            updater,
            "--flake",
            "--version=skip",
            "--no-src",
            "--override-filename",
            str(package),
            attribute,
        ],
        check=True,
    )
