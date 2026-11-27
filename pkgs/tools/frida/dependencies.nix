{
  callPackage,
  src,
  version,
  updateScript,
}:
let
  sources = callPackage ./sources.nix { };
in
{
  inherit src sources updateScript;
}
// callPackage ./dependencies/tools.nix { inherit src sources updateScript; }
// callPackage ./dependencies/caches.nix { inherit src version updateScript; }
