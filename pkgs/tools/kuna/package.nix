{
  lib,
  stdenv,
  stdenvNoCC,
  autoPatchelfHook,
  rustPlatform,
  buildPackages,
  fetchurl,
  nix-update-script,
  withDarwinSigning,
}:
let
  revision = "7b341790e20a2994dd19a4eb14525951d0406ab3";
  inherit (stdenv) hostPlatform;
  artifacts = {
    x86_64-linux = {
      target = "linux-x86_64";
      hash = "sha256-MRiwagweIJHWNNrFGgL+CN4xDRY3tDY4R+kt+22tcf0=";
    };
    aarch64-linux = {
      target = "linux-arm64";
      hash = "sha256-Rw8mkcNMkQLF6Gi9eQvHM0K3PzIjud13R9kjklivLNY=";
    };
    aarch64-darwin = {
      target = "macos-arm64";
      hash = "sha256-3y5xCKhv0LYMEOKhuZYeitOScKd/sDOlI6qOs/gs79c=";
    };
    x86_64-darwin = {
      target = "macos-x86_64";
      hash = "sha256-S0Ux+rLa9EnQMhAxKgi+JRPLC7xwGk6CE0lEeh+t32A=";
    };
  };
  useRelease = artifacts ? ${hostPlatform.system} && (!hostPlatform.isLinux || hostPlatform.isGnu);
  mkPackage = if useRelease then stdenvNoCC.mkDerivation else rustPlatform.buildRustPackage;
  updateScript = nix-update-script {
    attrPath = "kuna";
    extraArgs = [
      "--flake"
      "--override-filename"
      "pkgs/tools/kuna/package.nix"
    ]
    ++ map (system: "--custom-dep=binaryReleases.${system}") (builtins.attrNames artifacts);
  };
  common = {
    pname = "kuna";
    version = "1.1017";
    src = fetchurl {
      url = "https://github.com/Noelo-Lab/kuna/archive/${revision}.tar.gz";
      hash = "sha256-ss/6WZ9hkr5JSu8M8G5iDS23xjlKfnOytE8PpZ3M4q8=";
      passthru.rev = revision;
    };
    sourceRoot = "kuna-${revision}/decompiler";
    cargoHash = "sha256-EgCUP8J3NopinFx2NzvtGbH1eJ0vbVYRQIs72s7MIko=";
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
          inherit updateScript;
        };
      }
    );
in
mkPackage (
  finalAttrs:
  let
    sourceAttrs = if useRelease then common // { inherit (finalAttrs) version; } else finalAttrs;
  in
  (if useRelease then removeAttrs common [ "src" ] else common)
  // {
    cargoBuildFlags = [
      "-p"
      "kuna-cli"
    ];
    buildFeatures = [ "kuna-cli/embed-specs" ];
    env.KUNA_VERSION = finalAttrs.version;
    preBuild = lib.optionalString (!useRelease) ''
      # Compile the SLEIGH specifications into source builds only
      ${lib.meta.getExe finalAttrs.passthru.slacomp} -a ../specs
    '';

    postInstall = lib.optionalString (!useRelease) ''
      install -Dm644 ../LICENSE "$out/share/licenses/kuna/LICENSE"
      install -Dm644 ../NOTICE "$out/share/licenses/kuna/NOTICE"
    '';

    passthru = {
      inherit (sourceAttrs) src;
      sourceRevision = sourceAttrs.src.rev or null;
      sourceArchive = sourceAttrs.src;
      slacomp = buildSlacomp sourceAttrs;
      cargoDeps =
        if useRelease then (rustPlatform.buildRustPackage sourceAttrs).cargoDeps else finalAttrs.cargoDeps;
      binaryReleases = lib.mapAttrs (
        _: artifact:
        fetchurl {
          url = "https://github.com/Noelo-Lab/kuna/releases/download/v${finalAttrs.version}/kuna-v${finalAttrs.version}-${artifact.target}.tar.gz";
          inherit (artifact) hash;
        }
      ) artifacts;
      inherit updateScript;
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
      sourceProvenance = lib.optional useRelease lib.sourceTypes.binaryNativeCode;
    };
  }
  // lib.optionalAttrs useRelease {
    binaryRelease = finalAttrs.passthru.binaryReleases.${hostPlatform.system};
    nativeBuildInputs = lib.optional hostPlatform.isLinux autoPatchelfHook;
    buildInputs = lib.optional hostPlatform.isLinux (lib.getLib stdenv.cc.cc);
    dontUnpack = true;
    dontConfigure = true;
    dontBuild = true;
    dontStrip = true;
    installPhase = ''
      runHook preInstall
      tar -xf "$binaryRelease" --strip-components=1
      install -Dm755 kuna "$out/bin/kuna"
      install -Dm644 -t "$out/share/licenses/kuna" LICENSE NOTICE
      runHook postInstall
    '';
  }
)
