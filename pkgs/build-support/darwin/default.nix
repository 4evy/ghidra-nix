{ pkgs }:
let
  inherit (pkgs) lib;
  isDarwin = pkgs.stdenv.hostPlatform.isDarwin;
  hook = pkgs.makeSetupHook {
    name = "rcodesign-hook";
    # Darwin stdenv does not enable output signing by itself
    # This hook also propagates signingUtils for signIfRequired
    propagatedBuildInputs = [ pkgs.buildPackages.darwin.autoSignDarwinBinariesHook ];
    substitutions.rcodesign = pkgs.buildPackages.rcodesign;
  } ./sign-hook.sh;
  signingInputs = lib.optionals isDarwin [ hook ];
  signingAttrs = previous: {
    nativeBuildInputs = (previous.nativeBuildInputs or [ ]) ++ signingInputs;
  };
  withDarwinSigning = drv: if isDarwin then drv.overrideAttrs signingAttrs else drv;
  signingStdenv =
    stdenv:
    if isDarwin then pkgs.stdenvAdapters.overrideMkDerivationArgs signingAttrs stdenv else stdenv;
  signingBuilder =
    constructDrv:
    if isDarwin then
      lib.customisation.extendMkDerivation {
        inherit constructDrv;
        extendDrvArgs = _: signingAttrs;
      }
    else
      constructDrv;
in
{
  inherit withDarwinSigning;

  # Only project callPackage arguments change, never the Nixpkgs fixed point
  # Upstream packages keep their original compilers and dependencies
  scope = {
    inherit withDarwinSigning;
    stdenv = signingStdenv pkgs.stdenv;
    stdenvNoCC = signingStdenv pkgs.stdenvNoCC;
    clangStdenv = signingStdenv pkgs.clangStdenv;
    buildNpmPackage = signingBuilder pkgs.buildNpmPackage;
    rustPlatform = pkgs.rustPlatform // {
      buildRustPackage = signingBuilder pkgs.rustPlatform.buildRustPackage;
    };
    python3Packages = pkgs.python3Packages // {
      buildPythonPackage = signingBuilder pkgs.python3Packages.buildPythonPackage;
      buildPythonApplication = signingBuilder pkgs.python3Packages.buildPythonApplication;
      jpype1 = withDarwinSigning pkgs.python3Packages.jpype1;
    };

    # These inputs are overridden by project packages rather than constructed
    # with the scoped builders above. override retains the signing overrideAttrs
    jffi = withDarwinSigning pkgs.jffi;
    z3 = withDarwinSigning pkgs.z3;
    cutter = withDarwinSigning pkgs.cutter;
    sigrok-cli = withDarwinSigning pkgs.sigrok-cli;
    wabt = withDarwinSigning pkgs.wabt;
    unicorn = withDarwinSigning pkgs.unicorn;
    gdb = withDarwinSigning pkgs.gdb;
    esbuild = withDarwinSigning pkgs.esbuild;
    darwin =
      pkgs.darwin
      // lib.optionalAttrs isDarwin {
        libresolv = withDarwinSigning pkgs.darwin.libresolv;
      };
  };
}
