#!/usr/bin/env nix-shell
#! nix-shell -i python3.15 -p python315 jdk17

import os
import re
import subprocess
import sys
import zipfile
from itertools import chain, product
from pathlib import Path

SMALI_MODULES = ("dexlib2", "util", "smali", "baksmali")
APKTOOL_MODULES = (
    "brut.j.common",
    "brut.j.util",
    "brut.j.dir",
    "brut.j.xml",
    "brut.j.yaml",
    "brut.apktool/apktool-lib",
    "brut.apktool/apktool-cli",
)
EXECUTABLE_SUFFIXES = (".class", ".dex", ".so", ".dylib", ".dll", ".exe", ".o", ".a")
EXECUTABLE_HEADERS = (
    b"\xca\xfe\xba\xbe",
    b"\x7fELF",
    b"dex\n",
    b"\xcf\xfa\xed\xfe",
    b"\xfe\xed\xfa\xcf",
    b"\xce\xfa\xed\xfe",
    b"\xfe\xed\xfa\xce",
    b"\xca\xfe\xba\xbf",
    b"\xbf\xba\xfe\xca",
    b"\xbe\xba\xfe\xca",
    b"!<arch>\n",
    b"MZ",
)


def verify_framework(framework):
    # The framework is resource data, not a precompiled Java application
    with zipfile.ZipFile(framework) as archive:
        files = (member for member in archive.infolist() if not member.is_dir())
        for member in files:
            with archive.open(member) as content:
                header = content.read(8)
            if member.filename.lower().endswith(
                EXECUTABLE_SUFFIXES
            ) or header.startswith(EXECUTABLE_HEADERS):
                raise RuntimeError(
                    "Executable content in framework: " + member.filename
                )


def copy_resources(source_root, classes, framework, version):
    files = (
        (resources, path)
        for resources in source_root.glob("**/src/main/resources")
        for path in resources.rglob("*")
        if path.info.is_file()
    )
    for resources, path in files:
        relative = path.relative_to(resources)
        if "prebuilt" in relative.parts and path != framework:
            continue
        destination = classes / relative
        destination.parent.mkdir(parents=True, exist_ok=True)
        if path.suffix != ".properties":
            path.copy(destination)
            continue
        text = path.read_text(encoding="utf-8")
        for key, value in (("${version}", version), ("${gitrev}", "")):
            text = text.replace(key, value)
        destination.write_text(text, encoding="utf-8")


def build(smali, deps, version):
    root = Path.cwd()
    classes = root / "classes"
    classes.mkdir()
    generated = root / "generated"
    generated.mkdir()
    classpath = os.pathsep.join(map(str, sorted(deps.glob("*.jar"))))

    # Generate lexer and parsers from the pinned grammar sources
    generators = [
        (
            "org.antlr.Tool",
            "-o",
            generated,
            "-lib",
            generated,
            smali / "third_party/smali/src/main/antlr" / grammar,
        )
        for grammar in ("smaliParser.g", "smaliTreeWalker.g")
    ]
    generators.append(
        ("jflex.Main", "-d", generated, smali / "smali/src/main/jflex/smaliLexer.jflex")
    )
    for invocation in generators:
        subprocess.run(["java", "-cp", classpath, *map(str, invocation)], check=True)

    source_roots = chain(
        (
            base / module / "src/main/java"
            for base, module in product((smali, smali / "third_party"), SMALI_MODULES)
        ),
        (root / module / "src/main/java" for module in APKTOOL_MODULES),
        (generated,),
    )
    sources = sorted(chain.from_iterable(path.rglob("*.java") for path in source_roots))
    (root / "sources.list").write_text("\n".join(map(str, sources)), encoding="utf-8")
    subprocess.run(
        [
            "javac",
            "--release",
            "8",
            "-encoding",
            "UTF-8",
            "-cp",
            classpath,
            "-d",
            str(classes),
            "@sources.list",
        ],
        check=True,
    )

    framework = (
        root
        / "brut.apktool/apktool-lib/src/main/resources/prebuilt/android-framework.jar"
    )
    verify_framework(framework)
    smali_version = re.search(
        r"^version = '([^']+)'", (smali / "build.gradle").read_text(), re.MULTILINE
    )[1]
    for source_root, resource_version in ((root, version), (smali, smali_version)):
        copy_resources(source_root, classes, framework, resource_version)
    for token in generated.rglob("*.tokens"):
        token.copy_into(classes)
    subprocess.run(
        [
            "jar",
            "--create",
            "--file",
            "apktool.jar",
            "--date=1980-01-01T00:00:02Z",
            "--main-class",
            "brut.apktool.Main",
            "-C",
            str(classes),
            ".",
        ],
        check=True,
    )


if __name__ == "__main__":
    build(Path(sys.argv[1]), Path(sys.argv[2]), sys.argv[3])
