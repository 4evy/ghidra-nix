#!/usr/bin/env nix-shell
#! nix-shell -i python3.15 -p python315 llvmPackages.clang-unwrapped llvmPackages.lld
"""Export MinGW's compiler-derived Windows declarations as DWARF PE images"""

import argparse
import json
import subprocess
from pathlib import Path
from string import Template

DATA = Path(__file__).parent / "data"
CATALOG = json.loads((DATA / "catalog.json").read_text(encoding="utf-8"))
TARGETS = CATALOG["targets"]
HEADERS = tuple(CATALOG["headers"])
OPTIONAL_HEADERS = tuple(CATALOG["optional_headers"])
# These are coverage assertions, not the declaration inventory
REPRESENTATIVES = CATALOG["representatives"]
REPRESENTATIVE_TYPES = set(CATALOG["representative_types"])
ASSERTIONS = Template((DATA / "assertions.h").read_text(encoding="utf-8"))


def declarations(ast):
    """Read declarations in translation-unit scope, not members or locals"""
    for node in ast.get("inner", ()):
        if node["kind"] in ("LinkageSpecDecl", "ExternCContextDecl"):
            yield from declarations(node)
        else:
            yield node


def inventory(ast, validate=True):
    functions = {}
    types = {}
    for node in declarations(ast):
        name = node.get("name", "")
        if not name or not name.isascii() or not name.isidentifier():
            continue
        if node.get("isImplicit") or name.startswith("__builtin_"):
            continue
        kind = node["kind"]
        if kind == "FunctionDecl":
            if node.get("storageClass") == "static":
                continue
            # Compiler intrinsics are not addressable external API declarations
            if any(child["kind"] == "BuiltinAttr" for child in node.get("inner", ())):
                continue
            if any(child["kind"] == "CompoundStmt" for child in node.get("inner", ())):
                continue
            functions[name] = sum(
                child["kind"] == "ParmVarDecl" for child in node.get("inner", ())
            )
        elif kind == "TypedefDecl":
            if node.get("type", {}).get("qualType") == "void":
                continue
            types["typedef_" + name] = (name, name)
        elif kind in ("RecordDecl", "EnumDecl"):
            tag = "enum" if kind == "EnumDecl" else node.get("tagUsed", "struct")
            types[tag + "_" + name] = (tag + " " + name, name)
    if not validate:
        return sorted(functions), sorted(types.items())
    missing = sorted(REPRESENTATIVES.keys() - functions.keys())
    if missing:
        raise ValueError("Missing Windows declarations: " + ", ".join(missing))
    for name, count in REPRESENTATIVES.items():
        if functions[name] != count:
            raise ValueError(
                f"Unexpected parameter count for {name}: {functions[name]}"
            )
    if len(functions) < 1000:
        raise ValueError(f"Unexpectedly small Windows inventory: {len(functions)}")
    named_types = {name for _, name in types.values()}
    missing_types = sorted(REPRESENTATIVE_TYPES - named_types)
    if missing_types:
        raise ValueError("Missing Windows types: " + ", ".join(missing_types))
    return sorted(functions), sorted(types.items())


def preamble(headers):
    missing = [name for name in HEADERS if not (headers / name).is_file()]
    if missing:
        raise ValueError("Missing MinGW headers: " + ", ".join(missing))
    selected = [
        *HEADERS,
        *(name for name in OPTIONAL_HEADERS if (headers / name).is_file()),
    ]
    return (
        "#define WINVER 0x0a00\n"
        "#define _WIN32_WINNT 0x0a00\n"
        "#define NTDDI_VERSION 0x0a000000\n"
        "#define CINTERFACE 1\n" + "".join(f"#include <{name}>\n" for name in selected)
    )


def write_json(path, value):
    path.write_text(
        json.dumps(value, indent=2, ensure_ascii=True) + "\n", encoding="utf-8"
    )


def build(headers, output, clang, linker):
    headers = headers.resolve(strict=True)
    output = output.resolve()
    output.mkdir(parents=True, exist_ok=True)
    includes = preamble(headers)
    for architecture, (target, machine, pointer_size) in TARGETS.items():
        directory = output / architecture
        directory.mkdir(exist_ok=True)
        all_functions = []
        all_types = []
        objects = []
        # WinHTTP and WinINet deliberately define incompatible URL types
        groups = (
            includes,
            "#include <winsock2.h>\n#include <windows.h>\n#include <winhttp.h>\n",
        )
        for group, group_includes in enumerate(groups):
            functions, types, obj = compile_group(
                headers,
                output,
                directory,
                target,
                pointer_size,
                clang,
                group,
                group_includes,
                set(all_functions),
                set(all_types),
            )
            all_functions.extend(functions)
            all_types.extend(types)
            objects.append(str(obj))
        write_json(directory / "functions.json", sorted(all_functions))
        write_json(directory / "types.json", sorted(all_types))
        subprocess.run(
            [
                linker,
                "/dll",
                "/noentry",
                "/nodefaultlib",
                "/debug:dwarf",
                "/lldmingw",
                "/opt:noref",
                "/opt:noicf",
                "/timestamp:0",
                "/manifest:no",
                "/safeseh:no",
                "/noimplib",
                "/subsystem:windows",
                f"/machine:{machine}",
                f"/out:{output / ('windows-' + architecture + '.dll')}",
                *objects,
            ],
            check=True,
        )
        print(
            f"{architecture}: {len(all_functions)} functions, {len(all_types)} named types",
            flush=True,
        )


def compile_group(
    headers,
    output,
    directory,
    target,
    pointer_size,
    clang,
    group,
    includes,
    seen_functions,
    seen_types,
):
    source = directory / f"windows-{group}.c"
    source.write_text(includes, encoding="utf-8")
    command = [
        clang,
        "-target",
        target,
        "-x",
        "c",
        "-std=gnu11",
        "-fms-extensions",
        "-nostdlibinc",
        "-isystem",
        str(headers),
        "-Wno-deprecated-declarations",
        "-Wno-pragma-pack",
    ]
    # An on-disk dump avoids retaining the original JSON text in memory
    ast_path = directory / "declarations.json"
    with ast_path.open("w", encoding="utf-8") as stream:
        subprocess.run(
            [*command, "-fsyntax-only", "-Xclang", "-ast-dump=json", str(source)],
            stdout=stream,
            check=True,
        )
    with ast_path.open(encoding="utf-8") as stream:
        functions, types = inventory(json.load(stream), validate=group == 0)
    ast_path.unlink()
    functions = [name for name in functions if name not in seen_functions]
    types = [(key, value) for key, value in types if key not in seen_types]
    if (
        group == 0
        and (headers / "xinput.h").is_file()
        and "XInputGetState" not in functions
    ):
        raise ValueError("xinput.h did not expose XInputGetState")
    assertions = (
        ASSERTIONS.substitute(
            pointer_size=pointer_size,
            overlapped_size=20 if pointer_size == 4 else 32,
            unicode_string_size=8 if pointer_size == 4 else 16,
            object_attributes_size=24 if pointer_size == 4 else 48,
        )
        if group == 0
        else ""
    )
    # Pointer values are deliberately inert, never calls or fake API bodies
    # Nonzero initializers give every carrier file-backed DWARF storage
    carriers = "".join(
        f"__declspec(dllexport) __typeof__(&{name}) ghidra_type_{name} = "
        f"(__typeof__(&{name}))1;\n"
        for name in functions
    )
    named_carriers = "".join(
        f"__declspec(dllexport) {spelling} *ghidra_typeinfo_{key} = ({spelling} *)1;\n"
        for key, (spelling, _) in types
    )
    # Header aliases can shadow declarations or repeat a struct keyword
    unshadow = "".join(
        f"#undef {name}\n"
        for name in sorted(set(functions) | {name for _, (_, name) in types})
    )
    source.write_text(
        includes + unshadow + assertions + carriers + named_carriers, encoding="utf-8"
    )
    obj = directory / f"windows-{group}.obj"
    subprocess.run(
        [
            *command,
            "-g",
            "-gdwarf-4",
            "-fstandalone-debug",
            "-fno-eliminate-unused-debug-types",
            "-fdebug-compilation-dir=/ghidra/windows",
            f"-ffile-prefix-map={headers}=/mingw/include",
            f"-ffile-prefix-map={output}=/ghidra/windows",
            "-c",
            str(source),
            "-o",
            str(obj),
        ],
        check=True,
    )
    return functions, [key for key, _ in types], obj


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument(
        "headers", type=Path, help="MinGW-w64 installed include directory"
    )
    parser.add_argument(
        "output", type=Path, help="Destination for PE images and metadata"
    )
    parser.add_argument("--clang", default="clang", help="Unwrapped Clang executable")
    parser.add_argument(
        "--linker", default="lld-link", help="Matching LLVM COFF linker"
    )
    args = parser.parse_args()
    build(args.headers, args.output, args.clang, args.linker)


if __name__ == "__main__":
    main()
