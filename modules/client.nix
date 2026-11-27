{ lib, pkgs, ... }:
{
  options.programs.ghidra = {
    enable = lib.options.mkEnableOption "Ghidra";
    package = lib.options.mkPackageOption pkgs "ghidra" { };
  };
}
