{
  pkgs ? import <nixpkgs> { },
  ghidraBase ? pkgs.ghidra.ghidraBase or pkgs.ghidra,
}:
let
  ghidraLib = import ./lib { inherit (pkgs) lib; };
  darwinSigning = import ./pkgs/build-support/darwin { inherit pkgs; };
  # Share helpers through callPackage and newScope without overlaying pkgs
  scope = pkgs.lib.makeScope pkgs.newScope (
    _:
    darwinSigning.scope
    // {
      # Keep the upstream base outside the project package fixed point
      inherit ghidraBase;
      inherit (ghidraLib)
        buildGhidraExtension
        buildJniJar
        buildRustNodeAddon
        stageSourceTrees
        ;
    }
  );
  inherit (scope) callPackage;
  # Export packages only, never makeScope's helpers or its recursive scope
  ghidraPackages = import ./pkgs/ghidra { inherit pkgs callPackage; };
  tools = import ./pkgs/tools {
    inherit pkgs callPackage;
    inherit (scope) withDarwinSigning;
  };
  reaPackages = import ./pkgs/rea {
    inherit
      pkgs
      callPackage
      ghidraPackages
      tools
      ;
  };
in
ghidraPackages // tools // reaPackages
