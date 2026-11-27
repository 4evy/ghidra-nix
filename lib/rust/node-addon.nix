{ lib }:
/**
  Build a Cargo workspace's Node-API cdylib as an installable .node addon

  ```nix
  # buildRustNodeAddon is supplied by the package call scope
  let
    buildAddon = buildRustNodeAddon {
      inherit rustPlatform stdenv;
    };
  in
  buildAddon {
    pname = "rollup-binding";
    version = "4.62.4";
    inherit src cargoHash;
    cargoPackage = "bindings_napi";
    nodeAddonName = "rollup";
  }
  ```

  cargoPackage selects the workspace member and its library name, with hyphens
  converted to underscores as Cargo does by default. nodeAddonName defaults
  to cargoPackage and names the installed lib/<nodeAddonName>.node file

  Cargo builds, dependency vendoring and fixups remain Nixpkgs' responsibility
  The install phase selects the host target and cargoBuildType, rather than
  globbing artifacts or assuming a Unix shared-library suffix. Standard hooks,
  fixed-point arguments, cargoBuildFlags and overrideAttrs remain available
*/
{
  rustPlatform,
  stdenv,
}:
lib.customisation.extendMkDerivation {
  constructDrv = rustPlatform.buildRustPackage;
  extendDrvArgs =
    finalAttrs:
    {
      cargoPackage,
      nodeAddonName ? finalAttrs.cargoPackage,
      cargoBuildFlags ? [ ],
      ...
    }@args:
    {
      inherit cargoPackage nodeAddonName;
      cargoBuildFlags = cargoBuildFlags ++ [
        "-p"
        finalAttrs.cargoPackage
      ];
      passthru = (args.passthru or { }) // {
        inherit (finalAttrs) cargoPackage nodeAddonName;
        binding = "${finalAttrs.finalPackage}/lib/${finalAttrs.nodeAddonName}.node";
      };
      installPhase =
        args.installPhase or ''
          runHook preInstall
          mkdir -p "$out/lib"
          cp -- "''${CARGO_TARGET_DIR:-target}/"${lib.strings.escapeShellArg "${stdenv.hostPlatform.rust.cargoShortTarget}/${finalAttrs.cargoBuildType}/lib${lib.strings.replaceStrings [ "-" ] [ "_" ] finalAttrs.cargoPackage}${stdenv.hostPlatform.extensions.sharedLibrary}"} \
            "$out/lib/"${lib.strings.escapeShellArg "${finalAttrs.nodeAddonName}.node"}
          runHook postInstall
        '';
    };
}
