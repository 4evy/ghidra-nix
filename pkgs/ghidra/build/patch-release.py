import subprocess
import sys
from collections import defaultdict
from pathlib import Path
from zipfile import ZipFile


def patch(source, patch_file):
    subprocess.run(["patch", "-p1", "-i", patch_file], cwd=source, check=True)


def update_jar(jar, tree, entries):
    subprocess.run(
        [
            "jar",
            "--update",
            "--date=1980-01-01T00:00:02Z",
            "--file",
            jar,
            *[str(entry.relative_to(tree)) for entry in entries],
        ],
        cwd=tree,
        check=True,
    )


def apply(distribution, patches):
    # The release includes the matching Java sources. Compile only changed
    # classes, then update their owning JARs, including generated inner classes
    work = Path("release-patches").resolve()
    sources = defaultdict(list)
    for name in (
        "0002-Append-Nix-module-root.patch",
        "0010-Preserve-Windows-DWARF-calling-conventions.patch",
        "0012-Seed-platform-archive-metadata.patch",
    ):
        patch_file = patches / name
        targets = [
            Path(line.removeprefix("+++ b/"))
            for line in patch_file.read_text().splitlines()
            if line.startswith("+++ b/") and line.endswith(".java")
        ]
        for target in targets:
            module, entry = str(target).split("/src/main/java/")
            module = Path(module)
            sources[module].append(Path(entry))
            destination = work / target
            destination.parent.mkdir(parents=True, exist_ok=True)
            if destination.exists():
                continue
            source_zip = distribution / module / "lib" / f"{module.name}-src.zip"
            with ZipFile(source_zip) as archive:
                if entry in archive.namelist():
                    destination.write_bytes(archive.read(entry))
        patch(work, patch_file)

    classes = work / "classes"
    subprocess.run(
        [
            "javac",
            "--release",
            "25",
            "-proc:none",
            "-encoding",
            "UTF-8",
            "-cp",
            ":".join(
                str(path) for path in sorted(distribution.glob("Ghidra/*/*/lib/*.jar"))
            ),
            "-d",
            classes,
            *[
                work / module / "src/main/java" / entry
                for module, entries in sources.items()
                for entry in entries
            ],
        ],
        check=True,
    )
    for module, entries in sources.items():
        generated = []
        for entry in entries:
            primary = classes / entry.with_suffix(".class")
            generated.append(primary)
            generated.extend(sorted(primary.parent.glob(f"{primary.stem}$*.class")))
        libraries = distribution / module / "lib"
        update_jar(libraries / f"{module.name}.jar", classes, generated)
        source_root = work / module / "src/main/java"
        update_jar(
            libraries / f"{module.name}-src.zip",
            source_root,
            [source_root / entry for entry in entries],
        )

    # Log4j resolves the BSim config's relative XIncludes inside its own JAR
    bsim = distribution / "Ghidra/Features/BSim/lib/BSim.jar"
    generic = distribution / "Ghidra/Framework/Generic/lib/Generic.jar"
    resources = work / "Ghidra/Features/BSim/src/main/resources"
    resources.mkdir(parents=True)
    with ZipFile(bsim) as archive:
        config = archive.extract("bsim.log4j.xml", resources)
    with ZipFile(generic) as archive:
        appenders = [
            Path(archive.extract(name, resources))
            for name in archive.namelist()
            if name.startswith("log4j-appender-") and name.endswith(".xml")
        ]
    patch(work, patches / "0009-Include-shared-BSim-logging-resources.patch")
    update_jar(bsim, resources, [Path(config), *appenders])
    patch(distribution, patches / "0011-Use-managed-Python-for-PyGhidra.patch")


if __name__ == "__main__":
    apply(Path(sys.argv[1]).resolve(), Path(sys.argv[2]).resolve())
