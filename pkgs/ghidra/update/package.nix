{
  lib,
  writeShellApplication,
  nix-update-script,
  nix,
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
  dependencyUpdate = nix-update-script {
    attrPath = "ghidra";
    extraArgs = [
      "--flake"
      "--version=skip"
      "--no-src"
      "--override-filename"
      "pkgs/ghidra/source.nix"
    ];
  };
  updater = writeShellApplication {
    name = "update-ghidra";
    runtimeInputs = [ nix ];
    text = ''
      ${lib.strings.escapeShellArgs sourceUpdate} "$@"
      source=$(nix build --no-link --print-out-paths "path:$PWD#ghidra.src")
      ${python315.interpreter} ${./python.py} "$source" pkgs/ghidra/python/packages.nix
      # nix-update calls mitmCache.updateScript, retaining the Nix lock recorder
      ${lib.strings.escapeShellArgs dependencyUpdate}
    '';
  };
in
[ (lib.meta.getExe updater) ]
