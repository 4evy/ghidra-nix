{
  lib,
  writeShellApplication,
  nix-update-script,
  nix,
  curl,
  python315,
}:
let
  sourceUpdate = nix-update-script {
    attrPath = "ghidra";
    extraArgs = [
      "--flake"
      "--src-only"
      "--version-regex"
      "^Ghidra_(.*)_build$"
      "--override-filename"
      "pkgs/ghidra/source.nix"
    ];
  };
  updater = writeShellApplication {
    name = "update-ghidra";
    runtimeInputs = [
      curl
      nix
    ];
    text = ''
      ${lib.strings.escapeShellArgs sourceUpdate} "$@"
      version=$(nix eval --raw "path:$PWD#ghidra.version")
      curl --fail --silent --show-error \
        "https://api.github.com/repos/NationalSecurityAgency/ghidra/releases/tags/Ghidra_''${version}_build" \
        | ${python315.interpreter} ${./release.py} pkgs/ghidra/source.nix
      source=$(nix build --no-link --print-out-paths "path:$PWD#ghidra.src")
      ${python315.interpreter} ${./python.py} "$source" pkgs/ghidra/python/packages.nix
    '';
  };
in
[ (lib.meta.getExe updater) ]
