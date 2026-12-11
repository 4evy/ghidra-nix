{
  lib,
  opencode,
}:
let
  version = "2.5.1";
in
if lib.versionOlder opencode.version version then
  opencode.overrideAttrs (
    final: previous: {
      inherit version;
      src = previous.src.override {
        tag = "v${final.version}";
        hash = "sha256-X+eH+8sXI22E69d5zDWLtISmPag/T/32Q8qt7euEM2c=";
      };
      bunDeps = previous.bunDeps.overrideAttrs (_: {
        inherit (final) version src;
        outputHash = "sha256-JD3M2ZXdpoOSLM6KawcIaSvYvPe0FDRtvhLalgnf3pA=";
      });
      passthru = removeAttrs previous.passthru [ "updateScript" ];
    }
  )
else
  opencode
