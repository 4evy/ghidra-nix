{
  ghidraBase,
  callPackage,
  fetchurl,
}:
let
  version = "12.2";
  releaseDate = "20261016";
  releaseHash = "sha256-LCzXdts8H2oJe6QYkiN4rDZJyt1ehEpvXwiK5iinvmc=";
  releaseName = "NIX";
  distroDirectory = "ghidra_${version}_PUBLIC";
  distroPrefix = "${distroDirectory}_${releaseDate}";
in
{
  inherit
    version
    releaseName
    distroDirectory
    distroPrefix
    ;
  release = fetchurl {
    url = "https://github.com/NationalSecurityAgency/ghidra/releases/download/Ghidra_${version}_build/${distroPrefix}.zip";
    hash = releaseHash;
  };
  # Keep Nixpkgs' commit metadata population and Git database cleanup
  src = ghidraBase.src.override {
    rev = "Ghidra_${version}_build";
    hash = "sha256-cShsTAyn96ChXr776ViQ8ij7ddx53F/YXuu4XVdbHW4=";
  };
  updateScript = callPackage ./update/package.nix { };
}
