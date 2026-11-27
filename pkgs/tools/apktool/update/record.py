#!/usr/bin/env nix-shell
#! nix-shell -i python3.15 -p python315 nix '(gradle_9.override { java = jdk17; })'

import json
import re
import subprocess
import tempfile
import tomllib
from pathlib import Path
from string import Template


def source(attribute):
    return Path(
        subprocess.check_output(
            [
                "nix",
                "build",
                "--no-link",
                "--print-out-paths",
                f"path:.#apktool-source.{attribute}",
            ],
            text=True,
        ).strip()
    )


apktool = source("src")
smali = source("smaliSource")
catalog = tomllib.loads((apktool / "gradle/libs.versions.toml").read_text())
coordinates = []
for name, spec in catalog["libraries"].items():
    if name in {"baksmali", "smali", "junit", "r8", "xmlunit"}:
        continue
    version = spec["version"]
    if isinstance(version, dict):
        version = catalog["versions"][version["ref"]]
    coordinates.append(f"{spec['module']}:{version}")
# These are the release support libraries used by the direct javac build
smali_build = (smali / "build.gradle").read_text()
for name in ("guava", "findbugs", "antlr_runtime", "antlr", "stringtemplate"):
    coordinates.append(re.search(rf"{name}: '([^']+)'", smali_build)[1])
coordinates.append(
    re.search(r"jcommanderVersion = '(com.beust:jcommander:[^']+)'\n}", smali_build)[1]
)
# JFlex is a build tool pinned by this packaging, not an APKtool runtime library
manifest = Path("pkgs/tools/apktool/deps.json")
jflex_url = json.loads(manifest.read_text())["jflex"]["url"]
jflex_version = jflex_url.split("/")[-2]
coordinates.append(f"de.jflex:jflex:{jflex_version}")
with tempfile.TemporaryDirectory(prefix="apktool-gradle-") as directory:
    work = Path(directory)
    (work / "settings.gradle").write_text("rootProject.name = 'apktool-support'\n")
    (work / "build.gradle").write_text(
        Template(Path(__file__).with_name("support.gradle.in").read_text()).substitute(
            dependencies="".join(
                f"    implementation '{coordinate}'\n" for coordinate in coordinates
            )
        )
    )
    subprocess.run(
        [
            "gradle",
            "--no-daemon",
            "--project-dir",
            directory,
            "--gradle-user-home",
            str(work / "gradle-home"),
            "recordSupport",
        ],
        check=True,
    )
    manifest.write_text((work / "support.json").read_text())
