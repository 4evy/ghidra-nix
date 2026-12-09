import sys
from pathlib import Path


def link_remainder(source, destination):
    for entry in source.iterdir():
        target = destination / entry.name
        if target.is_symlink():
            continue
        if target.is_dir():
            link_remainder(entry, target)
        elif not target.exists():
            target.symlink_to(entry)


def merge_sdk(sources, runtime, destination):
    destination.mkdir(parents=True, exist_ok=True)
    for entry in sources.iterdir():
        target = destination / entry.name
        other = runtime / entry.name
        if entry.is_dir() and other.is_dir():
            merge_sdk(entry, other, target)
        else:
            target.symlink_to(entry)
    for entry in runtime.iterdir():
        target = destination / entry.name
        if not target.is_symlink() and not target.exists():
            target.symlink_to(entry)


if __name__ == "__main__":
    action, *paths = sys.argv[1:]
    if action == "client":
        source, destination = map(Path, paths)
        root = destination / "lib/ghidra"
        # Only materialize directories where the client adds or replaces files
        for path in (
            destination / "share",
            root / "support",
            root / "Ghidra/Framework/Utility/lib",
            root / "Ghidra/Features",
        ):
            path.mkdir(parents=True, exist_ok=True)
        link_remainder(source, destination)
    elif action == "sdk":
        merge_sdk(*map(Path, paths))
    else:
        raise ValueError(f"Unknown tree assembly mode: {action}")
