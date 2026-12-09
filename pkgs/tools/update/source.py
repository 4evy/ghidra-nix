#!/usr/bin/env nix-shell
#! nix-shell -i python3.15 -p 'python315.withPackages (ps: [ ps.requests ps.semantic-version ])' nix-update

import argparse
import io
import json
import re
import subprocess
import sys
import tarfile
import tomllib
import urllib.parse
from pathlib import Path

import requests
from semantic_version import NpmSpec, Version

# Resolve publication commits before asking nix-update to refresh source and
# dependency hashes, so a version can never refer to an unchanged source pin


def fetch(url):
    """Return a checked response for JSON, text, or archive consumers"""
    response = requests.get(url, headers={"User-Agent": "ghidra-nix-updater"})
    response.raise_for_status()
    return response


def metadata(name, version="latest"):
    name = urllib.parse.quote(name, safe="")
    if version == "stable":
        versions = fetch(f"https://registry.npmjs.org/{name}").json()["versions"]
        stable = [
            candidate
            for candidate in versions
            if re.fullmatch(r"\d+\.\d+\.\d+", candidate)
        ]
        return versions[max(stable, key=Version)]
    return fetch(f"https://registry.npmjs.org/{name}/{version}").json()


def raw(repository, revision, filename):
    return fetch(
        f"https://raw.githubusercontent.com/{repository}/{revision}/{filename}"
    )


def revision(value):
    if not re.fullmatch(r"[0-9a-f]{40}", value):
        raise ValueError(f"Not a source commit: {value!r}")
    return value


def replace_assignment(text, name, value):
    text, count = re.subn(
        rf'(\b{re.escape(name)} = ")[^"\n]*(";)',
        lambda match: match[1] + value + match[2],
        text,
    )
    if count != 1:
        raise ValueError(f"Expected one {name} assignment, found {count}")
    return text


def pin(filename, version, commit):
    path = Path(filename)
    text = path.read_text()
    text = replace_assignment(text, "version", version)
    text = replace_assignment(text, "revision", revision(commit))
    return path, text


def pin_npm_archive(text, published):
    if "npmHash = " not in text:
        return text
    return replace_assignment(text, "npmHash", published["dist"]["integrity"])


def pin_npm_platforms(text, package, version):
    platforms = re.findall(r'^\s+([\w-]+) = "sha512-', text, re.MULTILINE)
    if not platforms:
        raise ValueError(f"No native package pins for {package}")
    for platform in platforms:
        published = metadata(f"{package}-{platform}", version)
        text = replace_assignment(text, platform, published["dist"]["integrity"])
    return text


def refresh(command, attr, *options):
    subprocess.run([*command[:-1], *options, attr], check=True)


def main():
    config = json.loads(sys.argv[1])
    parser = argparse.ArgumentParser()
    parser.add_argument("--version", default="stable")
    options, forwarded = parser.parse_known_args(sys.argv[2:])
    selection = options.version
    filename = Path(config["filename"])
    current = filename.read_text()
    kind = config["sourceKind"]
    if selection == "skip":
        version = re.search(r'\bversion = "([^"]+)";', current)[1]
        if kind != "npmTag":
            commit = re.search(r'\brevision = "([0-9a-f]{40})";', current)[1]
    else:
        published = metadata(config["npmName"], selection)
        version = published["version"]
    repository = config["repository"]
    if kind == "npmTag":
        if selection != "skip":
            text = replace_assignment(current, "version", version)
            filename.write_text(pin_npm_platforms(text, config["npmBinding"], version))
        refresh(
            config["command"],
            config["attrPath"],
            "--override-filename",
            str(filename),
            *forwarded,
        )
        return
    if selection == "skip":
        pass
    elif kind == "lydell":
        # The npm README, unlike the fork's repository README, records the
        # exact Microsoft revision used to compile the published backends
        archive = fetch(published["dist"]["tarball"]).content
        with tarfile.open(fileobj=io.BytesIO(archive), mode="r:gz") as tar:
            readme = tar.extractfile("package/README.md").read().decode()
        commit = re.search(
            r"github.com/microsoft/node-pty/commit/([0-9a-f]{40})", readme
        )[1]
    elif kind == "evmole":
        # EVMole's trusted npm publication omits gitHead. Its unprefixed
        # release tag, not the independent go/v* tag, identifies the source
        commit = fetch(
            f"https://api.github.com/repos/{repository}/commits/{version}"
        ).json()["sha"]
    else:
        commit = published["gitHead"]
    revision(commit)
    changes = [pin(config["filename"], version, commit)]
    if selection != "skip":
        path, text = changes[0]
        changes[0] = path, pin_npm_archive(text, published)
    dependencies = config["lockedDependencies"]
    if dependencies:
        lock = raw(repository, commit, "package-lock.json").json()["packages"]
        for name, dependency in dependencies.items():
            locked = lock[f"node_modules/{name}"]
            locked_version = locked["version"]
            if name == "eckey-utils":
                path, text = changes[0]
                text = replace_assignment(text, "eckeyVersion", locked_version)
                changes[0] = (
                    path,
                    replace_assignment(text, "eckeyHash", locked["integrity"]),
                )
                continue
            path = Path(dependency["filename"])
            if name == "rollup":
                text = replace_assignment(path.read_text(), "version", locked_version)
                changes.append(
                    (path, pin_npm_platforms(text, "@rollup/rollup", locked_version))
                )
            else:
                locked = metadata(name, locked_version)
                path, text = pin(path, locked_version, locked["gitHead"])
                changes.append((path, pin_npm_archive(text, locked)))
    if kind == "lydell" and selection != "skip":
        package = raw(repository, commit, "package.json").json()
        requirement = package["dependencies"]["node-addon-api"]
        # Keep the reviewed positive-major caret policy, not every npm range
        if not re.fullmatch(r"\^([1-9]\d*)\.(\d+)\.(\d+)", requirement):
            raise ValueError(f"Review unsupported node-addon-api range: {requirement}")
        specification = NpmSpec(requirement)
        versions = fetch("https://registry.npmjs.org/node-addon-api").json()["versions"]
        selected = specification.select(
            Version(candidate)
            for candidate in versions
            if re.fullmatch(r"\d+\.\d+\.\d+", candidate)
        )
        if selected is None:
            raise ValueError(f"No stable node-addon-api release matches {requirement}")
        path, text = changes[0]
        changes[0] = (
            path,
            replace_assignment(text, "addonApiVersion", str(selected)),
        )
    if kind == "zlib":
        # zlib-streams vendors a particular gitlink, never latest madler/zlib
        submodule = fetch(
            f"https://api.github.com/repos/{repository}/contents/src/zlib?ref={commit}"
        ).json()
        if submodule["type"] != "submodule":
            raise ValueError("Expected src/zlib to remain a submodule")
        path, text = changes[0]
        changes[0] = (
            path,
            replace_assignment(text, "zlibRevision", revision(submodule["sha"])),
        )
    if kind == "evmole":
        lock = tomllib.loads(raw(repository, commit, "Cargo.lock").content.decode())
        bindgen = next(
            package["version"]
            for package in lock["package"]
            if package["name"] == "wasm-bindgen"
        )
        path, text = changes[0]
        text = re.sub(
            r"wasm-bindgen-cli_\d+_\d+_\d+",
            "wasm-bindgen-cli_" + bindgen.replace(".", "_"),
            text,
        )
        changes[0] = path, text
    for path, text in changes:
        path.write_text(text)
    command = config["command"]
    for dependency in dependencies.values():
        if "attrPath" in dependency:
            refresh(command, dependency["attrPath"])
    extra = {
        "npmRelease": ["--custom-dep=sourceArchive"],
        "zlib": ["--custom-dep=zlibSource"],
        "lydell": ["--custom-dep=addonApi"],
    }.get(kind, [])
    refresh(command, config["attrPath"], *extra, *forwarded)


if __name__ == "__main__":
    main()
