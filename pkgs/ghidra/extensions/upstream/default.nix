{
  pkgs,
  ghidra,
  upstream,
}:
let
  inherit (pkgs) lib;
  binaryFileToolkit = pkgs.callPackage ./ghidra-delinker-extension/binary-file-toolkit.nix { };
  installRelease = pkgs.callPackage ./install-release.nix { inherit ghidra; };
  ghidraVersion = "12.2";
  releases = {
    findcrypt = {
      version = "3.1.11";
      archiveDirectory = "GhidraFindcrypt";
      url = "https://github.com/antoniovazquezblanco/GhidraFindcrypt/releases/download/v${releases.findcrypt.version}/ghidra_12.2_PUBLIC_20261025_GhidraFindcrypt.zip";
      hash = "sha256-f81LZtRjlh5G1jf2tIivaB/cjEnlhcBALBXOHg7H3LE=";
    };
    ghidra-delinker-extension = {
      version = "0.9.3";
      archiveDirectory = "ghidra-delinker-extension";
      url = "https://github.com/boricj/ghidra-delinker-extension/releases/download/v${releases.ghidra-delinker-extension.version}/ghidra_12.2_PUBLIC_20261030_ghidra-delinker-extension.zip";
      hash = "sha256-QGCad6aZVZAWdzo0Gudv7itYs/RRTETnDlYCNmiTnjU=";
      # The runtime toolkit JARs are in lib; the build tree also contains test binaries
      exclude = [ "ghidra-delinker-extension/standalone/*" ];
    };
    ghidra-golanganalyzerextension = {
      version = "1.4.0";
      archiveDirectory = "GolangAnalyzerExtension";
      url = "https://github.com/mooncat-greenpy/Ghidra_GolangAnalyzerExtension/releases/download/${releases.ghidra-golanganalyzerextension.version}/ghidra_12.2_PUBLIC_20261026_GolangAnalyzerExtension.zip";
      hash = "sha256-WREJh921b4h25AtBzH/JjcjzhUo1ki6LnIMNc/SqdMw=";
    };
    lightkeeper = {
      version = "1.5.0";
      archiveDirectory = "lightkeeper";
      url = "https://github.com/WorksButNotTested/lightkeeper/releases/download/${releases.lightkeeper.version}/lightkeeper-${releases.lightkeeper.version}.zip";
      hash = "sha256-xGCwaFoqMcwesYUZOYxBSvCktWWhb/eZiy4Ubaj5r1Y=";
    };
    reva = {
      version = "7.3.2";
      archiveDirectory = "reverse-engineering-assistant";
      url = "https://github.com/cyberkaida/reverse-engineering-assistant/releases/download/v${releases.reva.version}/ghidra_12.2_PUBLIC_20261113_reverse-engineering-assistant.zip";
      hash = "sha256-btjjrEnnz31ePgGcGIZfAA5owz9PT913GC1Z8tPFCLY=";
    };
  };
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
      sourcePackage = base.overrideAttrs (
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
    if builtins.hasAttr name releases then
      installRelease (releases.${name} // { inherit ghidraVersion; }) sourcePackage
    else
      sourcePackage;
in
lib.attrsets.genAttrs sourceNames extension
