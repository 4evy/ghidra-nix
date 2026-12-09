{
  callPackage,
  extensionCatalog,
  withPlatformKnowledge ? true,
  ghidraSource,
  ghidraNative,
  ghidraBsimPostgresql,
  ghidraZ3,
  ghidraJna,
  ghidraFlatlaf,
  ghidraJython,
  jpype1,
  pythonPackages,
}:
let
  core = callPackage ./core.nix {
    inherit
      ghidraSource
      ghidraNative
      ghidraBsimPostgresql
      ghidraJna
      ghidraFlatlaf
      jpype1
      pythonPackages
      ;
  };
  knowledge = callPackage ./knowledge/install.nix { inherit core; };
in
callPackage ./build/client.nix {
  inherit
    core
    knowledge
    extensionCatalog
    ghidraZ3
    ghidraJython
    withPlatformKnowledge
    ;
}
