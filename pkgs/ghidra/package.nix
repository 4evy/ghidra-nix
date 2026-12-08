{
  callPackage,
  extensionCatalog,
  ...
}@args:
let
  core = callPackage ./core.nix (removeAttrs args [ "extensionCatalog" ]);
  knowledge = callPackage ./knowledge/install.nix { inherit core; };
in
callPackage ./build/client.nix { inherit core knowledge extensionCatalog; }
