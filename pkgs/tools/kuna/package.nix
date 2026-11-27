{
  lib,
  rustPlatform,
  buildPackages,
  fetchurl,
  nix-update-script,
  withDarwinSigning,
}:
let
  revision = "f512b42106136096817990e6c04cd324b61f6c38";
  common = {
    pname = "kuna";
    version = "1.1007";
    src = fetchurl {
      url = "https://github.com/Noelo-Lab/kuna/archive/${revision}.tar.gz";
      hash = "sha256-XWhXm3Z4VbzA8iw8VPLzYGHEiygIW8Ye38kcNutnWEo=";
      passthru.rev = revision;
    };
    sourceRoot = "kuna-${revision}/decompiler";
    cargoHash = "sha256-z22PrtMo5z3uZAe3+Qc//mjxHEoOrfk1TpXZuARaYSg=";
    doCheck = false;
  };
  # The spec compiler runs on the build machine, including for cross builds
  buildSlacomp =
    finalAttrs:
    withDarwinSigning (
      buildPackages.rustPlatform.buildRustPackage {
        inherit (finalAttrs)
          version
          src
          sourceRoot
          cargoHash
          doCheck
          ;
        pname = "kuna-slacomp";
        cargoBuildFlags = [
          "-p"
          "kuna-slacomp"
        ];
        meta.mainProgram = "slacomp";
        passthru = {
          sourceRevision = finalAttrs.src.rev or null;
          sourceArchive = finalAttrs.src;
          updateScript = nix-update-script {
            attrPath = "kuna.slacomp";
            extraArgs = [
              "--flake"
              "--override-filename"
              "pkgs/tools/kuna/package.nix"
            ];
          };
        };
      }
    );
in
rustPlatform.buildRustPackage (
  finalAttrs:
  common
  // {
    cargoBuildFlags = [
      "-p"
      "kuna-cli"
    ];
    buildFeatures = [ "kuna-cli/embed-specs" ];
    env.KUNA_VERSION = finalAttrs.version;

    # Compile every vendored SLEIGH source before kuna-cli embeds the spec tree
    # Neither the compiler nor the processor specifications come from a release
    preBuild = ''
      ${lib.meta.getExe finalAttrs.passthru.slacomp} -a ../specs
    '';

    postInstall = ''
      install -Dm644 ../LICENSE "$out/share/licenses/kuna/LICENSE"
      install -Dm644 ../NOTICE "$out/share/licenses/kuna/NOTICE"
    '';

    passthru = {
      sourceRevision = finalAttrs.src.rev or null;
      sourceArchive = finalAttrs.src;
      slacomp = buildSlacomp finalAttrs;
      cargoDeps = finalAttrs.cargoDeps;
      updateScript = nix-update-script {
        attrPath = "kuna";
        extraArgs = [
          "--flake"
          "--override-filename"
          "pkgs/tools/kuna/package.nix"
        ];
      };
    };

    meta = {
      description = "Standalone Rust decompiler with embedded Sleigh processor specifications";
      homepage = "https://github.com/Noelo-Lab/kuna";
      license = lib.licenses.asl20;
      mainProgram = "kuna";
      platforms = [
        "x86_64-linux"
        "aarch64-linux"
        "x86_64-darwin"
        "aarch64-darwin"
      ];
    };
  }
)
