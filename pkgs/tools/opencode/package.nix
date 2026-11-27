{
  lib,
  opencode,
  stdenv,
}:
let
  version = "2.4.2";
in
if lib.versionOlder opencode.version version then
  opencode.overrideAttrs (
    final: previous: {
      inherit version;
      src = previous.src.override {
        tag = "v${final.version}";
        hash = "sha256-9TZ2myisKUFQGFsydllTiJYgCaUJ7snL2nYYdUVronY=";
      };
      node_modules = previous.node_modules.overrideAttrs (modules: {
        outputHash =
          if stdenv.hostPlatform.isDarwin then
            "sha256-tjdecBggHjaq2RJeA4VYB6cO2P/Nf8bh4OWZfK3MfSM="
          else
            "sha256-WePqTkaMeKOLyVQ5Cmygl+W+u0hw1j6spsBPcpQls4Q=";
        # Copy each dependency tree once, including its nested node_modules
        installPhase =
          builtins.replaceStrings
            [ ''find . -type d -name node_modules -exec cp -R --parents {} $out \;'' ]
            [ ''find . -type d -name node_modules -prune -exec cp -R --parents -t "$out" {} +'' ]
            modules.installPhase;
      });
      # The upstream updater cannot refresh both host-specific hashes here
      passthru = removeAttrs previous.passthru [ "updateScript" ];
    }
  )
else
  opencode
