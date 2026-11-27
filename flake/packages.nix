{ lib, ... }:
{
  perSystem =
    {
      config,
      final,
      pkgs,
      ...
    }:
    let
      # callPackage would add override attributes to the public package set
      packages = import ../default.nix {
        pkgs = final;
        # Reuse the upstream base when an earlier overlay already replaced Ghidra
        ghidraBase = pkgs.ghidra.ghidraBase or pkgs.ghidra;
      };
    in
    {
      # Keep unsupported attributes in the overlay for explicit downstream use
      overlayAttrs = packages;
      packages =
        lib.attrsets.filterAttrs (
          _: package: lib.meta.availableOn pkgs.stdenv.hostPlatform package
        ) packages
        // {
          default = lib.mkDefault config.packages.ghidra;
        };
    };
}
