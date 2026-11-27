#!/usr/bin/env nix-shell
#! nix-shell -i python3.15 -p python315 coreutils

import json
import os
import shutil
import subprocess
import sys
from pathlib import Path


def move(source, destination):
    destination.parent.mkdir(parents=True, exist_ok=True)
    source.move(destination)


def copy(source, destination):
    destination.parent.mkdir(parents=True, exist_ok=True)
    shutil.copy(source, destination)


def install(configuration):
    outputs = {
        name: Path(os.environ[name])
        for name in ("out", "doc", "sdk", "server", "extensions")
    }
    root = outputs["out"] / "lib/ghidra"
    sdk = outputs["sdk"] / "lib/ghidra"
    server = outputs["server"] / "lib/ghidra"
    extensions = outputs["extensions"]
    distribution = configuration["distroPrefix"]
    move(Path("build/dist") / distribution, root)

    # Native references enter the tree only after Gradle's source licensing scan
    for relative, source in configuration["nativeLinks"].items():
        destination = root / relative
        destination.parent.mkdir(parents=True, exist_ok=True)
        destination.symlink_to(source)
    dependencies = configuration["dependencies"]
    for relative, source in dependencies["jarLinks"].items():
        destination = root / relative
        destination.unlink()
        destination.symlink_to(source)
    for relative, directory in dependencies["wheelDirectories"].items():
        for wheel in Path(directory).glob("*.whl"):
            destination = root / relative / wheel.name
            destination.unlink(missing_ok=True)
            destination.symlink_to(wheel)
    inputs = extensions / "nix-support/native-inputs"
    inputs.parent.mkdir(parents=True, exist_ok=True)
    inputs.write_text("".join(f"{path}\n" for path in dependencies["extensionInputs"]))

    for name in ("GhidraAPI_javadoc.zip", "ghidra_stubs"):
        move(root / "docs" / name, outputs["doc"] / "share/doc/ghidra" / name)
    for relative in (
        "Ghidra/application.properties",
        "LICENSE",
        "server/svrREADME.html",
    ):
        copy(root / relative, server / relative)
    shutil.copytree(root / "licenses", server / "licenses", symlinks=True)

    # Use Gradle's resolved classpath, not a separately maintained server closure
    data = Path("Ghidra/Features/GhidraServer/data")
    runtime = Path("Ghidra/Features/GhidraServer/build/nix-runtime")
    modules = set()
    for entry in (root / data / "classpath.frag").read_text().splitlines():
        key, separator, value = entry.partition("=")
        if not separator or not key.startswith("wrapper.java.classpath."):
            continue
        relative = Path(value.removeprefix("${ghidra_home}/"))
        copy(runtime / relative, server / relative)
        modules.add(relative.parent.parent)
    for module in modules:
        copy(root / module / "Module.manifest", server / module / "Module.manifest")
    for name in ("classpath.frag", "serial.filter"):
        copy(root / data / name, server / data / name)

    catalog = extensions / "lib/ghidra/Extensions"
    move(root / "Extensions", catalog)
    archives = list(Path("build/dist").glob(f"{distribution}_*.zip"))
    if not archives:
        raise FileNotFoundError(f"No extension archives for {distribution}")
    for archive in archives:
        move(archive, catalog / "Ghidra" / archive.name)

    # Keep sources in the SDK, preserving paths without shell filename parsing
    archives = (
        path
        for path in root.rglob("*-src.zip")
        if path.is_file() and not path.is_symlink()
    )
    for archive in archives:
        move(archive, sdk / archive.relative_to(root))
    for subtree in (root / "Ghidra", root / "GPL"):
        for parent, directories, _files in subtree.walk():
            source = parent / "src"
            if "src" not in directories or source.is_symlink():
                continue
            directories.remove("src")
            move(source, sdk / source.relative_to(root))
    shutil.rmtree(root / "server")
    shutil.rmtree(root / "Ghidra/Features/GhidraServer")
    server_jar = Path("Ghidra/Features/GhidraServer/lib/GhidraServer.jar")
    (sdk / server_jar).parent.mkdir(parents=True, exist_ok=True)
    (sdk / server_jar).symlink_to(server / server_jar)
    # GNU cp preserves the SDK's existing source files and symlink merge rules
    runtime_paths = sorted(
        path for path in root.iterdir() if not path.name.startswith(".")
    )
    subprocess.run(["cp", "-rs", "--no-clobber", *runtime_paths, sdk], check=True)

    images = Path("Ghidra/Framework/Gui/src/main/resources/images")
    icons = {"32x32@2": images / "GhidraIcon64.png"}
    for icon in images.glob("GhidraIcon*.png"):
        size = icon.stem.removeprefix("GhidraIcon")
        icons[f"{size}x{size}"] = icon
    for size, icon in icons.items():
        destination = outputs["out"] / f"share/icons/hicolor/{size}/apps/ghidra.png"
        # install also sets new parent directories to 0755 regardless of umask
        subprocess.run(["install", "-Dm444", icon, destination], check=True)


if __name__ == "__main__":
    install(json.loads(Path(sys.argv[1]).read_text(encoding="utf-8")))
