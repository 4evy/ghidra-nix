#!/usr/bin/env nix-shell
#! nix-shell -i python3.15 -p python315 llvmPackages.clang-unwrapped llvmPackages.lld
"""Generate original Xbox kernel signatures from nxdk's CC0 declarations

Usage: generate.py NXDK_SOURCE OUTPUT [--clang clang] [--linker lld-link]
The PE DLL is a DWARF type container, not executable Xbox software
"""

import argparse
import hashlib
import json
import re
import shutil
import subprocess
from pathlib import Path

DATA = Path(__file__).parent / "data"
CATALOG = json.loads((DATA / "catalog.json").read_text(encoding="utf-8"))
PROVENANCE = CATALOG["provenance"]
REVISION = PROVENANCE["revision"]
SOURCE_URL = f"https://github.com/XboxDev/nxdk/tree/{REVISION}"
TARGET = PROVENANCE["target"]
SOURCE_FILES = tuple(CATALOG["source_files"])
PREAMBLE = (DATA / "preamble.h").read_text(encoding="utf-8")
EXPORT = re.compile(
    r"^\s*(@?[A-Za-z_][A-Za-z_0-9]*(?:@\d+)?)\s+@\s*(\d+)\s+NONAME(?:\s+(DATA))?\s*$"
)


def write_json(path, value):
    path.write_text(
        json.dumps(value, indent=2, sort_keys=True) + "\n", encoding="utf-8"
    )


def ordinal_map(path):
    entries = []
    for line in path.read_text(encoding="utf-8").splitlines():
        declaration = line.split(";", 1)[0].strip()
        if (
            not declaration
            or declaration == "EXPORTS"
            or declaration.startswith("LIBRARY ")
        ):
            continue
        match = EXPORT.fullmatch(declaration)
        if not match:
            raise ValueError(f"Unrecognized kernel export: {line}")
        decorated, ordinal, data = match.groups()
        name = re.sub(r"@\d+$", "", decorated.lstrip("@"))
        entries.append(
            {
                "ordinal": int(ordinal),
                "name": name,
                "link_name": decorated,
                "kind": "data" if data else "function",
            }
        )
    if not entries or len({entry["ordinal"] for entry in entries}) != len(entries):
        raise ValueError("Missing or duplicate kernel ordinals")
    return sorted(entries, key=lambda entry: entry["ordinal"])


def declarations(ast):
    functions = {}
    data = {}
    for node in ast.get("inner", []):
        if not any(
            child.get("kind") == "DLLImportAttr" for child in node.get("inner", [])
        ):
            continue
        name = node.get("name")
        if not name or not name.isascii() or not name.isidentifier():
            raise ValueError(f"Invalid external declaration name: {name!r}")
        item = {
            "name": name,
            "type": node["type"].get("desugaredQualType", node["type"]["qualType"]),
        }
        if node["kind"] == "FunctionDecl":
            item["parameters"] = [
                {"name": child.get("name", ""), "type": child["type"]["qualType"]}
                for child in node.get("inner", [])
                if child.get("kind") == "ParmVarDecl"
            ]
            item["variadic"] = node.get("variadic", False)
            functions[name] = item
        elif node["kind"] == "VarDecl":
            data[name] = item
    if not functions:
        raise ValueError("Clang found no imported Xbox kernel function declarations")
    return functions, data


def validate_representatives(functions, ordinals):
    create_file = functions["NtCreateFile"]
    expected = CATALOG["create_file_parameters"]
    if [parameter["type"] for parameter in create_file["parameters"]] != expected:
        raise ValueError(
            "NtCreateFile no longer has the original Xbox nine-argument signature"
        )
    if "stdcall" not in create_file["type"] or not create_file["type"].startswith(
        "NTSTATUS ("
    ):
        raise ValueError("NtCreateFile must return NTSTATUS with stdcall ABI")
    debug_print = functions["DbgPrint"]
    if (
        not debug_print["variadic"]
        or [parameter["type"] for parameter in debug_print["parameters"]] != ["PCSTR"]
        or not debug_print["type"].startswith("ULONG (")
    ):
        raise ValueError("DbgPrint must return ULONG and accept PCSTR plus varargs")
    by_name = {entry["name"]: entry for entry in ordinals}
    if by_name["NtCreateFile"]["ordinal"] != 190 or by_name["DbgPrint"]["ordinal"] != 8:
        raise ValueError("Unexpected original Xbox kernel ordinal mapping")


def build(source, output, clang, linker):
    source = source.resolve()
    output.mkdir(parents=True, exist_ok=True)
    output = output.resolve()
    for relative in SOURCE_FILES:
        text = (source / relative).read_text(encoding="utf-8")
        if (
            relative != "LICENSES/CC0-1.0.txt"
            and "SPDX-License-Identifier: CC0-1.0" not in text
        ):
            raise ValueError(f"Unrecognized source license: {relative}")

    translation_unit = output / "xboxkrnl.c"
    translation_unit.write_text(PREAMBLE, encoding="utf-8")
    flags = [
        "-target",
        TARGET,
        "-march=pentium3",
        "-std=gnu11",
        "-ffreestanding",
        "-fno-builtin",
        "-nostdinc",
        "-DNXDK",
        "-DXBOXKRNL_PREFER_KERNEL_EXPORT",
        "-I",
        str(source / "lib"),
        "-fdebug-compilation-dir=/ghidra/xbox",
        f"-fdebug-prefix-map={source}=/nxdk",
        f"-fdebug-prefix-map={output}=/ghidra-xbox",
    ]
    ast = json.loads(
        subprocess.run(
            [
                clang,
                *flags,
                "-Xclang",
                "-ast-dump=json",
                "-fsyntax-only",
                str(translation_unit),
            ],
            check=True,
            capture_output=True,
            text=True,
        ).stdout
    )
    functions, data = declarations(ast)
    named_types = sorted(
        {
            node["name"]
            for node in ast.get("inner", [])
            if node["kind"] == "TypedefDecl"
            and not node.get("isImplicit")
            and node["type"]["qualType"] != "void"
        }
    )
    if not {"OBJECT_ATTRIBUTES", "IO_STATUS_BLOCK", "PKDEFERRED_ROUTINE"} <= set(
        named_types
    ):
        raise ValueError("Missing original Xbox named kernel types")
    ordinals = ordinal_map(source / "lib/xboxkrnl/xboxkrnl.exe.def")
    validate_representatives(functions, ordinals)
    for entry in ordinals:
        entry["has_declaration"] = entry["name"] in (
            data if entry["kind"] == "data" else functions
        )
    names = sorted(functions)
    # Nonzero initialized storage survives PE loading without linking kernel imports
    carriers = "".join(
        f"__declspec(dllexport) __typeof__(&{name}) ghidra_type_{name} "
        f"= (__typeof__(&{name}))1;\n"
        for name in names
    )
    # Data carriers retain pointee types without mixing data into functions.json
    carriers += "".join(
        f"__declspec(dllexport) __typeof__(&{name}) ghidra_typeinfo_{name} "
        f"= (__typeof__(&{name}))1;\n"
        for name in sorted(data)
    )
    # Pointer aliases do not necessarily retain their public value typedefs
    carriers += "".join(
        f"__declspec(dllexport) {name} *ghidra_typeinfo_typedef_{name} = ({name} *)1;\n"
        for name in named_types
    )
    translation_unit.write_text(PREAMBLE + carriers, encoding="utf-8")
    object_file = output / "xbox-i686.o"
    compile_command = [
        clang,
        *flags,
        "-g",
        "-gdwarf-4",
        "-gno-column-info",
        "-fstandalone-debug",
        "-fno-eliminate-unused-debug-types",
        "-c",
        str(translation_unit),
        "-o",
        str(object_file),
    ]
    subprocess.run(compile_command, check=True)
    link_command = [
        linker,
        "/dll",
        "/noentry",
        "/nodefaultlib",
        "/machine:x86",
        "/debug:dwarf",
        "/timestamp:0",
        "/opt:noref",
        "/opt:noicf",
        "/noimplib",
        f"/out:{output / 'xbox-i686.dll'}",
        str(object_file),
    ]
    subprocess.run(link_command, check=True)
    write_json(output / "functions.json", names)
    write_json(
        output / "types.json",
        sorted(data) + ["typedef_" + name for name in named_types],
    )
    write_json(output / "signatures.json", [functions[name] for name in names])
    write_json(output / "data.json", [data[name] for name in sorted(data)])
    write_json(output / "ordinals.json", ordinals)
    sources = output / "source"
    for relative in SOURCE_FILES:
        destination = sources / relative
        destination.parent.mkdir(parents=True, exist_ok=True)
        shutil.copyfile(source / relative, destination)
    write_json(
        output / "provenance.json",
        {
            **PROVENANCE,
            "source": SOURCE_URL,
            "files": {
                relative: hashlib.sha256((source / relative).read_bytes()).hexdigest()
                for relative in SOURCE_FILES
            },
            "function_count": len(functions),
            "data_count": len(data),
            "named_type_count": len(named_types),
            "compiler_version": subprocess.run(
                [clang, "--version"], check=True, capture_output=True, text=True
            ).stdout.splitlines()[0],
            "compile_flags": [
                flag.replace(str(source), "/nxdk").replace(str(output), "/ghidra-xbox")
                for flag in flags
            ],
        },
    )


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("source", type=Path, help="pinned XboxDev/nxdk source root")
    parser.add_argument("output", type=Path)
    parser.add_argument("--clang", default="clang")
    parser.add_argument("--linker", default="lld-link")
    args = parser.parse_args()
    build(args.source, args.output, args.clang, args.linker)


if __name__ == "__main__":
    main()
