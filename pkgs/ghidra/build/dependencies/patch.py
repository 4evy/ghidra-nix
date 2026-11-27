#!/usr/bin/env nix-shell
#! nix-shell -i python3.15 -p python315

"""Remove downloaded native dependencies before staging source-built replacements"""

import re
import sys
from pathlib import Path

fetch = Path("gradle/support/fetchDependencies.gradle")
text = fetch.read_text()
marker = "// Download dependencies (if necessary) and verify their hashes"
assert marker in text
text = text.replace(marker, Path(sys.argv[1]).read_text() + marker)
fetch.write_text(text)
for build in Path("Ghidra").rglob("build.gradle"):
    text = build.read_text()
    text = re.sub(
        r'^distributePyDep\("[^"]+\.(?:whl|tar\.gz)"\)\s*$',
        "",
        text,
        flags=re.MULTILINE,
    )
    build.write_text(text)
for manifest in Path("Ghidra").rglob("Module.manifest"):
    text = re.sub(
        r"^MODULE FILE LICENSE: pypkg/dist/\S+\.(?:whl|tar\.gz) .*\n?",
        "",
        manifest.read_text(),
        flags=re.MULTILINE,
    )
    manifest.write_text(text)
