#!/usr/bin/env nix-shell
#! nix-shell -i python3.15 -p python315 nix nix-update

import re
import subprocess
import sys
import tomllib
from pathlib import Path

updater = sys.argv[1]
source = Path(
    subprocess.check_output(
        ["nix", "build", "--no-link", "--print-out-paths", "path:.#apktool-source.src"],
        text=True,
    ).strip()
)
catalog = tomllib.loads((source / "gradle/libs.versions.toml").read_text())
pins = {catalog["versions"][name] for name in ("smali", "baksmali")}
if len(pins) != 1:
    raise RuntimeError(f"APKtool requires distinct smali and baksmali sources: {pins}")
revision = pins.pop()
package = Path("pkgs/tools/apktool/package.nix")
text, count = re.subn(
    r"(https://github.com/iBotPeaches/smali/archive/)[^/]+(.tar.gz)",
    lambda match: match[1] + revision + match[2],
    package.read_text(),
)
if count != 1:
    raise RuntimeError("Missing pinned smali source")
package.write_text(text)
subprocess.run(
    [
        updater,
        "--flake",
        "--version=skip",
        "--no-src",
        "--override-filename",
        str(package),
        "apktool-source.smaliSource",
    ],
    check=True,
)
recorder = subprocess.check_output(
    [
        "nix",
        "build",
        "--no-link",
        "--print-out-paths",
        "path:.#apktool-source.dependencyRecorder",
    ],
    text=True,
).strip()
subprocess.run([str(Path(recorder) / "bin/record-apktool-dependencies")], check=True)
