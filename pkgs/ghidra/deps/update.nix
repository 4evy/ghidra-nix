{
  lib,
  writeShellScript,
  coreutils,
  nix,
  nixfmt,
  path,
  gradle,
  pkg,
}:
let
  # Only the recorder is evaluated, so data names its output, not an input lock
  recorder =
    (gradle.fetchDeps {
      inherit pkg;
      data = "/dev/stdout";
    }).updateScript;
in
writeShellScript "update-ghidra-deps" ''
  set -euo pipefail
  export PATH=${
    lib.strings.makeBinPath [
      coreutils
      nix
      nixfmt
    ]
  }:$PATH
  target="$PWD/pkgs/ghidra/deps.nix"
  test -f "$target"
  work=$(mktemp -d)
  output=""
  trap 'rm -rf "$work"; rm -f "$output"' EXIT
  output=$(mktemp "$target.XXXXXX")
  ${recorder} > "$work/deps.json"
  GHIDRA_DEPS_JSON="$work/deps.json" nix eval --impure --raw \
    --file ${./convert.nix} --apply 'f: f {
      lib = import ${path}/lib;
      input = builtins.getEnv "GHIDRA_DEPS_JSON";
    }' > "$output"
  nixfmt "$output"
  chmod 644 "$output"
  mv "$output" "$target"
''
