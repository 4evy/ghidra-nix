{ callPackage, ghidra }:
let
  source = callPackage ./source.nix { };
  extension = callPackage ./extension.nix { inherit ghidra source; };
in
{
  inherit extension;
  bridge = callPackage ./bridge.nix { inherit source; };
  headless = callPackage ./headless.nix { inherit ghidra extension; };
}
