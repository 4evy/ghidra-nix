#!/usr/bin/env nix-shell
#! nix-shell -i python3.15 -p 'python315.withPackages (ps: [ ps.requests ])' nix nix-update git

import configparser
import re
import subprocess
import sys
import tomllib
from pathlib import Path

import requests

UPDATER = sys.argv[1]
ROOT = Path("pkgs/tools/frida")


def run(*args):
    return subprocess.check_output(args, text=True).strip()


def update(attribute, filename, *flags):
    subprocess.run(
        [
            UPDATER,
            "--flake",
            "--version=skip",
            "--override-filename",
            str(filename),
            *flags,
            attribute,
        ],
        check=True,
    )


def rewrite(path, pattern, replacement):
    text, count = re.subn(pattern, replacement, path.read_text(), flags=re.MULTILINE)
    if count != 1:
        raise RuntimeError(f"Expected one match for {pattern!r} in {path}, got {count}")
    path.write_text(text)


def gitlink(owner, repo, revision, path):
    url = (
        f"https://api.github.com/repos/{owner}/{repo}/git/trees/{revision}?recursive=1"
    )
    response = requests.get(url)
    response.raise_for_status()
    tree = response.json()
    return next(entry["sha"] for entry in tree["tree"] if entry["path"] == path)


def github_source(url, revision):
    match = re.fullmatch(r"https://github\.com/([^/]+)/(.+?)(?:\.git)?", url)
    if match is None:
        raise RuntimeError(f"Expected a GitHub dependency URL, got {url!r}")
    return match[1], match[2], revision


source = Path(
    run("nix", "build", "--no-link", "--print-out-paths", "path:.#frida-core.src")
)
metadata = tomllib.loads((source / "releng/deps.toml").read_text())
manifest = ROOT / "sources.nix"
blocks = re.findall(
    r"^[ \t]+([\w-]+) = fetchFromGitHub \{(.*?)^[ \t]+\};",
    manifest.read_text(),
    re.DOTALL | re.MULTILINE,
)
if not blocks:
    raise RuntimeError("No dependency source blocks found in Frida manifest")
sources = {}
for name, block in blocks:
    if name in {"gvdb", "publicsuffix"}:
        continue
    if name in metadata:
        revision = metadata[name]["version"]
        url = metadata[name]["url"]
    else:
        wraps = list(source.glob(f"subprojects/*/subprojects/{name}.wrap"))
        if not wraps:
            raise RuntimeError(f"No upstream dependency pin for {name}")
        pins = set()
        for wrap in wraps:
            config = configparser.ConfigParser(interpolation=None)
            config.read(wrap)
            pin = config["wrap-git"]
            pins.add((pin["url"], pin["revision"]))
        if len(pins) != 1:
            raise RuntimeError(f"Conflicting upstream pins for {name}: {pins}")
        url, revision = pins.pop()
    sources[name] = github_source(url, revision)
glib_owner, glib_repo, glib_revision = sources["glib"]
sources["gvdb"] = (
    "GNOME",
    "gvdb",
    gitlink(glib_owner, glib_repo, glib_revision, "subprojects/gvdb"),
)
psl_owner, psl_repo, psl_revision = sources["libpsl"]
sources["publicsuffix"] = (
    "publicsuffix",
    "list",
    gitlink(psl_owner, psl_repo, psl_revision, "list"),
)
for name, (owner, repo, revision) in sources.items():
    for field, value in (("owner", owner), ("repo", repo), ("rev", revision)):
        rewrite(
            manifest,
            rf'(^[ \t]+{re.escape(name)} = fetchFromGitHub \{{\n(?:[^\n]*\n)*?[ \t]+{field} = ")[^"]+(";)',
            lambda match, value=value: match[1] + value + match[2],
        )
    update(f"frida-core.deps.sources.{name}", manifest, "--no-src")

tools = ROOT / "dependencies/tools.nix"
# Compiler dependencies, not the latest esbuild release, select the helper
compiler = source / "subprojects/frida-core/src/compiler"
esbuild_version = re.search(
    r"github.com/evanw/esbuild v([^\s]+)", (compiler / "go.mod").read_text()
)[1]
old_esbuild = re.search(
    r'pname = "frida-esbuild";\n    version = "([^"]+)";', tools.read_text()
)[1]
tools.write_text(tools.read_text().replace(old_esbuild, esbuild_version))
meson_version = re.search(
    r"^version = ['\"]([^'\"]+)",
    (source / "releng/meson/mesonbuild/coredata.py").read_text(),
    re.MULTILINE,
)[1]
rewrite(
    tools,
    r'(pname = "frida-meson";\n    version = ")[^"]+(";)',
    lambda match: match[1] + meson_version + match[2],
)
vala_source = Path(
    run(
        "nix",
        "build",
        "--no-link",
        "--print-out-paths",
        "path:.#frida-core.deps.sources.vala",
    )
)
vala_meson = (vala_source / "meson.build").read_text()
vala_version = re.search(r"version:\s*'([^']+)'", vala_meson)[1]
vala_api = re.search(r"vala_api_version = '([^']+)'", vala_meson)[1]
old_vala_api = re.search(r'vala-([^/"]+)', tools.read_text())[1]
rewrite(
    tools,
    r'(pname = "frida-vala";\n    version = ")[^"]+(";)',
    lambda match: match[1] + vala_version + match[2],
)
tools.write_text(
    tools.read_text()
    .replace(f"vala-{old_vala_api}", f"vala-{vala_api}")
    .replace(f"valac-{old_vala_api}", f"valac-{vala_api}")
)
update("frida-core.deps.esbuild", tools)
# All caches are rehashed after the recursive source and dependency pins settle
caches = ROOT / "dependencies/caches.nix"
update("frida-core.deps.goModules", caches, "--no-src")
for name in ("compiler", "barebone", "osanalytics", "reportcrash"):
    update(f"frida-core.deps.npm.{name}", caches, "--no-src")
# Node's lockfile comes from the matching recursive frida-node checkout
update("frida-node", ROOT / "package.nix")
