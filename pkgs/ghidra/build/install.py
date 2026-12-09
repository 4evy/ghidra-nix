import json
import os
import shutil
import sys
from pathlib import Path
from zipfile import ZipFile


def move(source, destination):
    destination.parent.mkdir(parents=True, exist_ok=True)
    source.move(destination)


def copy(source, destination):
    destination.parent.mkdir(parents=True, exist_ok=True)
    shutil.copy(source, destination, follow_symlinks=False)


def install(distribution, configuration):
    outputs = {
        name: Path(os.environ[name])
        for name in ("out", "doc", "sdk", "server", "extensions")
    }
    root = outputs["out"] / "lib/ghidra"
    sdk = outputs["sdk"] / "lib/ghidra"
    server = outputs["server"] / "lib/ghidra"
    move(distribution, root)

    # Keep only host binaries in native module directories
    for directory in (*root.glob("Ghidra/*/*/os"), *root.glob("GPL/*/os")):
        for platform in directory.iterdir():
            if platform.is_dir() and platform.name != configuration["platform"]:
                shutil.rmtree(platform)
    for relative, source in (
        configuration["nativeLinks"] | configuration["jarLinks"]
    ).items():
        destination = root / relative
        destination.parent.mkdir(parents=True, exist_ok=True)
        destination.unlink(missing_ok=relative in configuration["nativeLinks"])
        destination.symlink_to(source)

    for name in ("GhidraAPI_javadoc.zip", "ghidra_stubs"):
        move(root / "docs" / name, outputs["doc"] / "share/doc/ghidra" / name)
    for relative in (
        "Ghidra/application.properties",
        "LICENSE",
        "server/svrREADME.html",
    ):
        copy(root / relative, server / relative)
    shutil.copytree(root / "licenses", server / "licenses", symlinks=True)

    # Reuse the release's resolved classpath without retaining the GUI closure
    data = Path("Ghidra/Features/GhidraServer/data")
    modules = set()
    for entry in (root / data / "classpath.frag").read_text().splitlines():
        key, separator, value = entry.partition("=")
        if separator and key.startswith("wrapper.java.classpath."):
            relative = Path(value.removeprefix("${ghidra_home}/"))
            copy(root / relative, server / relative)
            modules.add(relative.parent.parent)
    for module in modules:
        copy(root / module / "Module.manifest", server / module / "Module.manifest")
    for name in ("classpath.frag", "serial.filter"):
        copy(root / data / name, server / data / name)

    move(root / "Extensions", outputs["extensions"] / "lib/ghidra/Extensions")
    # Keep sources in the SDK, preserving paths without shell filename parsing
    for archive in root.rglob("*-src.zip"):
        move(archive, sdk / archive.relative_to(root))
    for subtree in (root / "Ghidra", root / "GPL"):
        for parent, directories, _files in subtree.walk():
            if "src" in directories:
                directories.remove("src")
                source = parent / "src"
                move(source, sdk / source.relative_to(root))
    shutil.rmtree(root / "server")
    shutil.rmtree(root / "Ghidra/Features/GhidraServer")
    server_jar = Path("Ghidra/Features/GhidraServer/lib/GhidraServer.jar")
    (sdk / server_jar).parent.mkdir(parents=True, exist_ok=True)
    (sdk / server_jar).symlink_to(server / server_jar)

    images = "images/GhidraIcon"
    with ZipFile(root / "Ghidra/Framework/Gui/lib/Gui.jar") as archive:
        icons = {
            f"{size}x{size}": name
            for name in archive.namelist()
            if name.startswith(images)
            and name.endswith(".png")
            and (size := name.removeprefix(images).removesuffix(".png")).isdigit()
        }
        icons["32x32@2"] = icons["64x64"]
        for size, name in icons.items():
            destination = outputs["out"] / f"share/icons/hicolor/{size}/apps/ghidra.png"
            destination.parent.mkdir(parents=True, exist_ok=True)
            destination.write_bytes(archive.read(name))


if __name__ == "__main__":
    install(Path(sys.argv[1]), json.loads(sys.argv[2]))
