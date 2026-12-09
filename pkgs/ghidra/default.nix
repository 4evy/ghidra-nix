{ pkgs, callPackage }:
let
  ghidraSource = callPackage ./source.nix { };
  ghidraNative = callPackage ./native.nix { inherit ghidraSource; };
  ghidraBsimPostgresql = callPackage ./bsim/postgresql.nix { inherit ghidraSource; };
  ghidraZ3 = callPackage ./dependencies/z3.nix { };
  ghidraJna = callPackage ./dependencies/jna.nix { };
  ghidraFlatlaf = callPackage ./dependencies/flatlaf.nix { };
  ghidraJython = callPackage ./dependencies/jython/package.nix { };
  jpype1 = callPackage ./python/jpype.nix { };
  wheelFiles = callPackage ./python/wheels.nix { inherit ghidraSource; };
  pythonPackages = callPackage ./python/packages.nix {
    inherit ghidraSource jpype1 wheelFiles;
  };
  ghidra = callPackage ./package.nix {
    inherit
      ghidraSource
      ghidraNative
      ghidraBsimPostgresql
      ghidraZ3
      ghidraJna
      ghidraFlatlaf
      ghidraJython
      jpype1
      pythonPackages
      extensionCatalog
      ;
  };
  allegrex = callPackage ./extensions/allegrex/package.nix {
    inherit ghidra;
    ghidra-sleigh = ghidra.native.sleigh;
  };
  gamecube = callPackage ./extensions/gamecube/package.nix {
    inherit ghidra;
    ghidra-sleigh = ghidra.native.sleigh;
  };
  ghidraNativeaot = callPackage ./extensions/nativeaot/package.nix {
    inherit ghidra;
  };
  mcp = callPackage ./mcp { inherit ghidra; };
  extensionCatalog = import ./extensions/catalog.nix {
    inherit pkgs;
    packages = {
      inherit ghidra;
      ghidra-allegrex = allegrex;
      ghidra-gamecube-loader = gamecube;
      ghidra-nativeaot = ghidraNativeaot;
      ghidra-mcp-extension = mcp.extension;
      ghidra-z3 = ghidra.dependencies.z3;
    };
  };
in
{
  inherit ghidra;
  ghidra-minimal = ghidra.override { withPlatformKnowledge = false; };
  sevenzipjbinding = callPackage ./dependencies/sevenzipjbinding.nix { };
  ghidra-allegrex = allegrex;
  ghidra-gamecube-loader = gamecube;
  ghidra-nativeaot = ghidraNativeaot;
  ghidra-mcp-extension = mcp.extension;
  ghidra-mcp-bridge = mcp.bridge;
  ghidra-mcp-headless = mcp.headless;
  ghidra-mcp = ghidra.withExtensions (_: [ mcp.extension ]);
  ghidra-reva-mcp = callPackage ./mcp/reva.nix {
    inherit ghidra;
    inherit (ghidra.pythonPackages) pyghidra;
    reva = extensionCatalog.reva;
  };
  ghidra-full =
    (ghidra.withExtensions (_: builtins.attrValues extensionCatalog)).overrideAttrs
      (previous: {
        passthru = (previous.passthru or { }) // {
          extensionPackages = extensionCatalog;
        };
      });
  # Overlay attribute names must not force final.callPackage's fixed point
  inherit (ghidra.pythonPackages)
    pyghidra
    ghidratrace
    ghidragdb
    ghidralldb
    ghidradrgn
    ;
  ghidra-z3 = ghidra.dependencies.z3;
  ghidra-jna = ghidra.dependencies.jna;
  ghidra-flatlaf = ghidra.dependencies.flatlaf;
  ghidra-jython = ghidra.dependencies.jython;
  ghidra-native = ghidraNative // {
    meta = ghidraNative.meta // {
      mainProgram = "decompile";
    };
  };
  ghidra-sleigh = ghidraNative.sleigh // {
    meta = ghidraNative.meta // {
      mainProgram = "sleigh";
    };
  };
  ghidra-doc = ghidra.core.doc;
  ghidra-sdk = ghidra.sdk;
  ghidra-bundled-extensions = ghidra.core.extensions;
  ghidra-pyghidra = callPackage ./python/pyghidra.nix {
    inherit ghidra;
    inherit (ghidra.pythonPackages) pyghidra ghidratrace;
  };
  ghidra-bsim-postgresql = ghidraBsimPostgresql;
  ghidra-server = callPackage ./server.nix {
    inherit ghidra;
    jre = ghidra.jdk;
  };
}
