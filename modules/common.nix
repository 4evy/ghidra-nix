{
  lib,
  pkgs,
  ghidraPkgs,
  ...
}:
{
  imports = [
    ./ghidra.nix
    ./rea.nix
    ./services/bridge.nix
    ./ai
  ];
  # Direct file imports keep using the caller's toolchain
  _module.args = {
    ghidraPkgs = lib.mkOptionDefault pkgs;
    ghidraPackages = import ../default.nix { pkgs = ghidraPkgs; };
  };
}
