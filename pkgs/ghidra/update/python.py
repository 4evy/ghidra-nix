#!/usr/bin/env nix-shell
#! nix-shell -i python3.15 -p python315

"""Synchronize PyGhidra's independent version without importing its JNI runtime"""

import ast
import re
import sys
from pathlib import Path

source, target = map(Path, sys.argv[1:])
module = source / "Ghidra/Features/PyGhidra/src/main/py/src/pyghidra/__init__.py"
versions = [
    ast.literal_eval(node.value)
    for node in ast.parse(module.read_text()).body
    if isinstance(node, ast.Assign)
    and any(
        isinstance(name, ast.Name) and name.id == "__version__" for name in node.targets
    )
]
if len(versions) != 1 or not isinstance(versions[0], str):
    raise ValueError(f"Expected one literal PyGhidra version in {module}")

text = target.read_text()
updated, count = re.subn(
    r'(\bversion = ")[^"]+(";)',
    lambda match: f"{match[1]}{versions[0]}{match[2]}",
    text,
)
if count != 1:
    raise ValueError(
        f"Expected one independent Python version in {target}, found {count}"
    )
if updated != text:
    target.write_text(updated)
