#!/usr/bin/env nix-shell
#! nix-shell -i python3.15 -p python315

"""Register source-built wheels with Gradle's distribution and license scan"""

import json
import sys
from pathlib import Path

projects = json.loads(sys.argv[1])
licenses = json.loads(Path(sys.argv[2]).read_text())
for name, module in projects.items():
    project = Path("Ghidra", module)
    for wheel in sorted(Path("dependencies", name).glob("*.whl")):
        with (project / "build.gradle").open("a") as build:
            build.write(f'\ndistributePyDep("{wheel.name}")\n')
        license = licenses[wheel.name.split("-")[0]]
        with (project / "Module.manifest").open("a") as manifest:
            manifest.write(
                f"\nMODULE FILE LICENSE: pypkg/dist/{wheel.name} {license}\n"
            )
