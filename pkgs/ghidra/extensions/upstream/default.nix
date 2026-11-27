{
  pkgs,
  ghidra,
  upstream,
}:
let
  inherit (pkgs) lib;
  binaryFileToolkit = pkgs.callPackage ./ghidra-delinker-extension/binary-file-toolkit.nix { };
  sourceNames = [
    "findcrypt"
    "ghidralib"
    "ghidra-delinker-extension"
    "ghidra-firmware-utils"
    "ghidra-golanganalyzerextension"
    "ghidraninja-ghidra-scripts"
    "kaiju"
    "lightkeeper"
    "ret-sync"
    "reva"
  ];
  branchSources = [
    "ghidralib"
    "ghidraninja-ghidra-scripts"
    "ret-sync"
  ];
  cachedSources = [
    "ghidra-delinker-extension"
    "kaiju"
    "reva"
  ];
  extension =
    name:
    let
      source = pkgs.callPackage (./. + "/${name}/source.nix") { };
      base =
        if name == "ghidra-delinker-extension" then
          upstream.${name}.override { binary-file-toolkit = binaryFileToolkit; }
        else
          upstream.${name};
    in
    base.overrideAttrs (
      finalAttrs: previous:
      {
        inherit (source) version src;
        passthru =
          (previous.passthru or { })
          // {
            inherit source;
            updateScript = pkgs.nix-update-script {
              attrPath = "ghidra-full.extensionPackages.${name}";
              extraArgs = [
                "--flake"
                "--override-filename"
                "pkgs/ghidra/extensions/upstream/${name}/source.nix"
              ]
              ++ lib.lists.optional (builtins.elem name branchSources) "--version=branch";
            };
          }
          // lib.attrsets.optionalAttrs (name == "ghidra-delinker-extension") {
            inherit binaryFileToolkit;
          };
      }
      // lib.attrsets.optionalAttrs (name == "ret-sync") {
        # Current upstream already includes the Ghidra 11.2 highlighting fix
        patches = [ ];
      }
      // lib.attrsets.optionalAttrs (builtins.elem name cachedSources) {
        # Keep dependency recording in this checkout, not the Nixpkgs store tree
        mitmCache = ghidra.gradle.fetchDeps {
          pkg = finalAttrs.finalPackage;
          data = ./. + "/${name}/deps.json";
        };
      }
    );
in
lib.attrsets.genAttrs sourceNames extension
