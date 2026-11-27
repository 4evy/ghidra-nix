#!/usr/bin/env nix-shell
#! nix-shell -i python3.15 -E 'with import <nixpkgs> {}; mkShellNoCC { packages = [ python315 llvmPackages.clang-unwrapped ]; }'

"""Build CGSInternal function metadata and per-target DWARF objects for Ghidra

The standalone shell omits the host compiler wrapper for cross-target builds
"""

import argparse
import json
import re
import subprocess
from pathlib import Path
from textwrap import dedent

TARGETS = {
    "x86_64": "x86_64-apple-macosx10.9",
    "aarch64": "arm64-apple-macosx11",
}
DEBUG_FLAGS = ("-fblocks", "-g", "-gdwarf-4", "-fstandalone-debug")
COMMENTS = re.compile(r"/\*.*?\*/|//[^\n]*", re.DOTALL)
DECLARATIONS = re.compile(r"^CG_EXTERN\s+[^;]*?\b(\w+)\s*\(", re.MULTILINE)


def build(headers: Path, sdk: Path, output: Path):
    names = sorted(
        {
            name
            for header in headers.glob("*.h")
            for name in DECLARATIONS.findall(
                COMMENTS.sub("", header.read_text(encoding="utf-8"))
            )
        }
    )
    if not names:
        raise ValueError("No CGSInternal declarations found")

    output.mkdir(parents=True, exist_ok=True)
    source = output / "cgs.m"
    # Address zero is treated as missing DWARF storage by Ghidra's Mach-O importer
    preamble = dedent(f"""\
        #include <Foundation/Foundation.h>
        #include "{headers}/CGSInternal.h"
        unsigned long ghidra_types_anchor = 1;
        """)
    source.write_text(
        preamble
        + "".join(
            f"__typeof__(&{name}) ghidra_type_{name} = &{name};\n" for name in names
        ),
        encoding="utf-8",
    )
    (output / "functions.json").write_text(json.dumps(names) + "\n", encoding="utf-8")
    command = [
        "clang",
        "-isysroot",
        sdk,
        *DEBUG_FLAGS,
        *(
            f"-fdebug-prefix-map={path}={replacement}"
            for path, replacement in (
                (headers, "/CGSInternal"),
                (sdk, "/MacOSX.sdk"),
            )
        ),
        "-c",
        source,
    ]
    for architecture, target in TARGETS.items():
        subprocess.run(
            [*command, "-target", target, "-o", output / f"cgs-{architecture}.o"],
            check=True,
        )


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    for name, help_text in (
        ("headers", "directory containing the CGSInternal headers"),
        ("sdk", "macOS SDK root"),
        ("output", "destination for cgs.m, functions.json, and cgs-*.o"),
    ):
        parser.add_argument(name, type=Path, help=help_text)
    args = parser.parse_args()
    build(args.headers, args.sdk, args.output)


if __name__ == "__main__":
    main()
