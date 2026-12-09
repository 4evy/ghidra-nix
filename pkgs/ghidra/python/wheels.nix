{
  lib,
  runCommand,
  unzip,
  ghidraSource,
}:
let
  modules = import ./modules.nix;
  patterns = lib.mapAttrsToList (
    name: path: "${ghidraSource.distroDirectory}/Ghidra/${path}/pypkg/dist/${name}-*-py3-none-any.whl"
  ) modules;
in
runCommand "ghidra-release-wheels-${ghidraSource.version}" { nativeBuildInputs = [ unzip ]; } ''
  unzip -qj ${ghidraSource.release} ${lib.escapeShellArgs patterns} -d "$out"
''
