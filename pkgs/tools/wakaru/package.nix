{
  lib,
  stdenv,
  stdenvNoCC,
  autoPatchelfHook,
  rustPlatform,
  fetchurl,
  nix-update-script,
}:
let
  revision = "587c4b75a06a1cca57b83f9079aadb9201d95817";
  inherit (stdenv) hostPlatform;
  artifacts = {
    x86_64-linux = {
      target = "linux-x64";
      hash = "sha256-sY1yFaanpnpZBVB6fZMOOTsMOtOPPgpfQ+jsZHzsCyg=";
    };
    aarch64-linux = {
      target = "linux-arm64";
      hash = "sha256-t6eTvX2HP3dafn4r5W/uP+daINlCwCcaanJcfTjNX6M=";
    };
    aarch64-darwin = {
      target = "darwin-arm64";
      hash = "sha256-isku6fSemCkt8ILNsFeoIG9HPnZot54fg+Xz8mIQaxc=";
    };
  };
  useRelease = artifacts ? ${hostPlatform.system} && (!hostPlatform.isLinux || hostPlatform.isGnu);
  mkPackage = if useRelease then stdenvNoCC.mkDerivation else rustPlatform.buildRustPackage;
  cargoHash = "sha256-28BDqwGAOaZzbQxBmY19fjeB1U+JnFH4bbo4l6XBdjI=";
  cargoBuildFlags = [
    "-p"
    "wakaru-cli"
  ];
in
mkPackage (
  finalAttrs:
  {
    pname = "wakaru";
    version = "1.18.0";

    src = fetchurl {
      url = "https://github.com/pionxzh/wakaru/archive/${revision}.tar.gz";
      hash = "sha256-zBcmHT5Z4dhBifqz1M9rDmd3zcQdMlukdJac/XqnqwY=";
      passthru.rev = revision;
    };

    inherit cargoHash cargoBuildFlags;
    doCheck = false;

    postInstall = ''
      install -Dm644 LICENSE "$out/share/licenses/wakaru/LICENSE"
      install -Dm644 docs/cli.md "$out/share/doc/wakaru/cli.md"
      install -Dm644 \
        crates/core/tests/bundles/webpack-gen/dist/wp5-cjs-min/bundle.js \
        "$out/share/wakaru/fixtures/webpack5.js"
    '';

    passthru =
      let
        binaryReleases = lib.mapAttrs (
          _: artifact:
          fetchurl {
            url = "https://github.com/pionxzh/wakaru/releases/download/v${finalAttrs.version}/wakaru-${artifact.target}.tar.gz";
            inherit (artifact) hash;
          }
        ) artifacts;
      in
      {
        inherit binaryReleases;
        binary = "${finalAttrs.finalPackage}/bin/wakaru";
        smokeFixture = "${finalAttrs.finalPackage}/share/wakaru/fixtures/webpack5.js";
        sourceRevision = revision;
        sourceArchive = finalAttrs.src;
        cargoDeps =
          if useRelease then
            (rustPlatform.buildRustPackage {
              inherit (finalAttrs) pname version src;
              inherit cargoHash cargoBuildFlags;
            }).cargoDeps
          else
            finalAttrs.cargoDeps;
        updateScript = nix-update-script {
          attrPath = "wakaru";
          extraArgs = [
            "--flake"
            "--override-filename"
            "pkgs/tools/wakaru/package.nix"
          ]
          ++ map (system: "--custom-dep=binaryReleases.${system}") (builtins.attrNames artifacts);
        };
      };

    meta = {
      description = "JavaScript decompiler and bundle unpacker";
      homepage = "https://github.com/pionxzh/wakaru";
      changelog = "https://github.com/pionxzh/wakaru/blob/v${finalAttrs.version}/CHANGELOG.md";
      license = lib.licenses.asl20;
      mainProgram = "wakaru";
      platforms = [
        "x86_64-linux"
        "aarch64-linux"
        "aarch64-darwin"
      ];
      sourceProvenance = lib.optional useRelease lib.sourceTypes.binaryNativeCode;
    };
  }
  // lib.optionalAttrs useRelease {
    binaryRelease = finalAttrs.passthru.binaryReleases.${hostPlatform.system};
    nativeBuildInputs = lib.optional hostPlatform.isLinux autoPatchelfHook;
    buildInputs = lib.optional hostPlatform.isLinux (lib.getLib stdenv.cc.cc);
    dontConfigure = true;
    dontBuild = true;
    dontStrip = true;
    installPhase = ''
      runHook preInstall
      tar -xf "$binaryRelease" wakaru
      install -Dm755 wakaru "$out/bin/wakaru"
      runHook postInstall
    '';
  }
)
