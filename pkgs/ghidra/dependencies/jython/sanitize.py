#!/usr/bin/env nix-shell
#! nix-shell -i python3.15 -p python315

import csv
import io
import sys
import zipfile
from pathlib import Path

NATIVE_SUFFIXES = (".so", ".dylib", ".jnilib", ".dll", ".exe", ".a")
ARCHIVE_SUFFIXES = (".whl", ".jar", ".zip")


def rewrite(data, native_pairs=()):
    entries = {}
    with zipfile.ZipFile(io.BytesIO(data)) as archive:
        for item in archive.infolist():
            name = item.filename
            if name.lower().endswith(NATIVE_SUFFIXES):
                continue
            content = archive.read(item)
            entries[name] = (
                rewrite(content) if name.endswith(ARCHIVE_SUFFIXES) else content
            )

    # Wheel installers consult RECORD, so remove entries for omitted launchers
    records = (name for name in entries if name.endswith(".dist-info/RECORD"))
    for name in records:
        rows = csv.reader(io.StringIO(entries[name].decode()))
        output = io.StringIO()
        writer = csv.writer(output, lineterminator="\n")
        writer.writerows(row for row in rows if row[0] in entries)
        entries[name] = output.getvalue().encode()
    entries.update(
        (resource, Path(source).read_bytes()) for source, resource in native_pairs
    )

    output = io.BytesIO()
    with zipfile.ZipFile(output, "w", compression=zipfile.ZIP_DEFLATED) as archive:
        for name, content in sorted(entries.items()):
            info = zipfile.ZipInfo(name, (1980, 1, 1, 0, 0, 0))
            info.compress_type = zipfile.ZIP_DEFLATED
            info.external_attr = (
                (0o40755 << 16 | 0x10) if name.endswith("/") else (0o100644 << 16)
            )
            archive.writestr(info, content)
    return output.getvalue()


if __name__ == "__main__":
    source, destination, *native_pairs = sys.argv[1:]
    Path(destination).write_bytes(
        rewrite(
            Path(source).read_bytes(),
            zip(native_pairs[::2], native_pairs[1::2], strict=True),
        )
    )
