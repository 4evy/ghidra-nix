{ ghidraBase, callPackage }:
let
  version = "12.2";
in
{
  inherit version;
  # Keep Nixpkgs' commit metadata population and Git database cleanup
  src = ghidraBase.src.override {
    rev = "Ghidra_${version}_build";
    hash = "sha256-cShsTAyn96ChXr776ViQ8ij7ddx53F/YXuu4XVdbHW4=";
  };
  updateScript = callPackage ./update/package.nix { };
}
