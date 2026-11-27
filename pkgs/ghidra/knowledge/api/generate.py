#!/usr/bin/env nix-shell
#! nix-shell -i python3.15 -p python315 llvmPackages.clang-unwrapped llvmPackages.lld

"""Compile upstream C API declarations into ABI-specific DWARF carriers"""

import argparse
import json
import re
import subprocess
from bisect import bisect_right
from pathlib import Path

TARGETS = json.loads(
    (Path(__file__).parent / "data" / "targets.json").read_text(encoding="utf-8")
)


def declarations(ast):
    """Read translation-unit declarations, not members or function locals"""
    for node in ast.get("inner", ()):
        if node["kind"] in ("LinkageSpecDecl", "ExternCContextDecl"):
            yield from declarations(node)
        else:
            yield node


def library_ranges(preprocessed, headers):
    """Map physical preprocessed offsets back to the library's own headers"""
    marker = re.compile(rb'^#\s*\d+\s+("(?:\\.|[^"])*")')
    headers = headers.resolve()
    owned_files = {}
    offsets, owned = [0], [False]
    offset = 0
    with preprocessed.open("rb") as stream:
        for line in stream:
            match = marker.match(line)
            if match:
                filename = json.loads(match[1])
                if filename not in owned_files:
                    owned_files[filename] = (
                        Path(filename).resolve().is_relative_to(headers)
                    )
                offsets.append(offset + len(line))
                owned.append(owned_files[filename])
            offset += len(line)
    return offsets, owned


def in_library(node, offsets, owned):
    location = node.get("loc", {})
    location = location.get("expansionLoc", location)
    offset = location.get("offset")
    return offset is not None and owned[bisect_right(offsets, offset) - 1]


def build(args):
    args.output.mkdir(parents=True, exist_ok=True)
    target_flags = json.loads(args.target_flags.read_text(encoding="utf-8"))
    includes = "".join(f"#include <{header}>\n" for header in args.include)
    function_prefixes = tuple(args.function_prefix)
    type_prefixes = tuple(args.type_prefix)
    for profile, target in TARGETS.items():
        directory = args.output / profile
        headers = args.headers / profile if args.per_target_headers else args.headers
        directory.mkdir(exist_ok=True)
        source = directory / f"{args.name}.c"
        source.write_text(includes, encoding="utf-8")
        command = [
            "clang",
            "-target",
            target,
            "-ffreestanding",
            "-std=gnu11",
            "-nostdlibinc",
            "-Wno-deprecated-declarations",
            "-I",
            str(headers),
            *target_flags[profile],
            *args.clang_arg,
        ]
        # Preprocessing gives every AST location a physical offset in one file
        # Prefixes alone can mistake SDK names such as ASYNC_* for OpenSSL APIs
        preprocessed = directory / f"{args.name}.i"
        subprocess.run([*command, "-E", source, "-o", preprocessed], check=True)
        offsets, owned = library_ranges(preprocessed, headers)
        ast_path = directory / "declarations.json"
        with ast_path.open("w", encoding="utf-8") as stream:
            subprocess.run(
                [*command, "-Xclang", "-ast-dump=json", "-fsyntax-only", preprocessed],
                check=True,
                stdout=stream,
            )
        with ast_path.open(encoding="utf-8") as stream:
            ast = json.load(stream)
        ast_path.unlink()
        preprocessed.unlink()
        nodes = list(declarations(ast))
        functions = {
            node["name"]: node
            for node in nodes
            if node["kind"] == "FunctionDecl"
            and node.get("name", "").startswith(function_prefixes)
            and node["name"] not in args.exclude_function
            and in_library(node, offsets, owned)
            and node.get("storageClass") != "static"
            and not any(
                child["kind"] in ("BuiltinAttr", "CompoundStmt")
                for child in node.get("inner", ())
            )
        }
        names = sorted(functions)
        type_declarations = {}
        for node in nodes:
            name = node.get("name", "")
            if (
                not name
                or not name.startswith(type_prefixes)
                or name in args.exclude_type
                or not in_library(node, offsets, owned)
            ):
                continue
            kind = node["kind"]
            if kind == "TypedefDecl":
                type_declarations[name] = (name, name)
            elif kind == "RecordDecl" and node.get("completeDefinition"):
                tag = node["tagUsed"]
                type_declarations[f"{tag}_{name}"] = (f"{tag} {name}", name)
            elif kind == "EnumDecl" and any(
                child["kind"] == "EnumConstantDecl" for child in node.get("inner", ())
            ):
                type_declarations[f"enum_{name}"] = (f"enum {name}", name)
        types = sorted(type_declarations)
        missing_functions = set(args.require_function) - set(names)
        missing_types = set(args.require_type) - {
            name for _, name in type_declarations.values()
        }
        if missing_functions or missing_types:
            raise ValueError(
                f"Missing {args.name} declarations for {profile}: "
                f"functions={sorted(missing_functions)}, types={sorted(missing_types)}"
            )
        if profile == "windows-x86":
            # Keep the declared entry ABI distinct from nested callback ABIs
            expected = args.windows_convention.removeprefix("__")
            for name, node in functions.items():
                convention = re.search(
                    r"__attribute__\(\((cdecl|stdcall|fastcall|thiscall|vectorcall)\)\)$",
                    node["type"]["qualType"],
                )
                actual = convention.group(1) if convention else "cdecl"
                if actual != expected:
                    raise ValueError(
                        f"Unexpected Windows convention for {args.name}/{name}: {actual}"
                    )
        windows = profile.startswith("windows-")
        attribute = "__declspec(dllexport) " if windows else ""
        # Ghidra treats address zero as missing storage in Mach-O DWARF
        source.write_text(
            includes
            + "unsigned long ghidra_types_anchor = 1;\n"
            + "".join(
                f"{attribute}__typeof__(&{name}) ghidra_type_{name} = "
                f"(__typeof__(&{name}))1;\n"
                for name in names
            )
            + "".join(
                f"{attribute}{type_declarations[name][0]} *ghidra_typeinfo_{name} = "
                f"({type_declarations[name][0]} *)1;\n"
                for name in types
            ),
            encoding="utf-8",
        )
        (directory / "functions.json").write_text(json.dumps(names) + "\n")
        (directory / "types.json").write_text(json.dumps(types) + "\n")
        obj = directory / f"{args.name}.o"
        subprocess.run(
            [
                *command,
                "-g",
                "-gdwarf-4",
                "-fstandalone-debug",
                f"-fdebug-compilation-dir=/ghidra/{args.name}",
                f"-fdebug-prefix-map={headers}=/api-headers",
                f"-fdebug-prefix-map={args.output}=/api-knowledge",
                "-c",
                source,
                "-o",
                obj,
            ],
            check=True,
        )
        if windows:
            subprocess.run(
                [
                    "lld-link",
                    *(
                        ["/lldmingw", "/safeseh:no", "/opt:noicf"]
                        if target.endswith("windows-gnu")
                        or any(
                            flag.startswith("--target=")
                            and flag.endswith("windows-gnu")
                            for flag in target_flags[profile]
                        )
                        else []
                    ),
                    "/dll",
                    "/noentry",
                    "/nodefaultlib",
                    "/debug:dwarf",
                    "/opt:noref",
                    "/noimplib",
                    "/timestamp:0",
                    f"/out:{directory / (args.name + '.dll')}",
                    str(obj),
                ],
                check=True,
            )
        print(
            f"{args.name}/{profile}: {len(names)} functions, {len(types)} named types",
            flush=True,
        )


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("headers", type=Path, help="Upstream include root")
    parser.add_argument("output", type=Path)
    parser.add_argument("--name", required=True)
    parser.add_argument("--include", action="append", required=True)
    parser.add_argument("--function-prefix", action="append", required=True)
    parser.add_argument("--type-prefix", action="append", required=True)
    parser.add_argument("--target-flags", type=Path, required=True)
    parser.add_argument("--per-target-headers", action="store_true")
    parser.add_argument(
        "--windows-convention", choices=("__cdecl", "__stdcall"), required=True
    )
    parser.add_argument("--clang-arg", action="append", default=[])
    parser.add_argument("--require-function", action="append", default=[])
    parser.add_argument("--require-type", action="append", default=[])
    parser.add_argument("--exclude-function", action="append", default=[])
    parser.add_argument("--exclude-type", action="append", default=[])
    build(parser.parse_args())


if __name__ == "__main__":
    main()
