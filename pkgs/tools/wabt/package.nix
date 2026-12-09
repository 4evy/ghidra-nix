{
  lib,
  stdenv,
  stdenvNoCC,
  autoPatchelfHook,
  buildPackages,
  wabt,
  fetchFromGitHub,
  fetchurl,
  openssl,
  nix-update-script,
}:
let
  inherit (stdenv) hostPlatform;
  artifacts = {
    x86_64-linux = {
      target = "linux-x64";
      hash = "sha256-hIlUB6a7uA6RjzOxay+yIGAhwVC2vJ/292EmOnRasTE=";
    };
    aarch64-linux = {
      target = "linux-arm64";
      hash = "sha256-p2MsHMZvcIhkQYQuz1ov+pGpjHngJgWUWEUSNK0BPqg=";
    };
    aarch64-darwin = {
      target = "macos-arm64";
      hash = "sha256-P2VHebQ2xijbPKQyPFFTiBX1+8iHptXzuxwY02KB4kA=";
    };
  };
  useRelease = artifacts ? ${hostPlatform.system} && (!hostPlatform.isLinux || hostPlatform.isGnu);
  source = wabt.overrideAttrs (
    finalAttrs: old: {
      version = "1.0.42";
      src = fetchFromGitHub {
        owner = "WebAssembly";
        repo = "wabt";
        rev = "ff0ef7e0009402740c805a9744c09b05be063e48";
        hash = "sha256-z0y8pCLTpgPc8vkmfuF/bEdjcdcNxSGKlq3RtNzQJlc=";
      };
      buildInputs = (old.buildInputs or [ ]) ++ [ openssl ];
      cmakeFlags = [
        "-DBUILD_TESTS=OFF"
        "-DBUILD_LIBWASM=OFF"
        "-DCMAKE_PROJECT_VERSION=${finalAttrs.version}"
      ];
      doCheck = false;
      passthru = (old.passthru or { }) // {
        inherit openssl;
        binDirectory = "${finalAttrs.finalPackage}/bin";
        sourceArchive = finalAttrs.src;
        sourceRevision = finalAttrs.src.rev;
        binaryReleases = lib.mapAttrs (
          _: artifact:
          fetchurl {
            url = "https://github.com/WebAssembly/wabt/releases/download/${finalAttrs.version}/wabt-${finalAttrs.version}-${artifact.target}.tar.gz";
            inherit (artifact) hash;
          }
        ) artifacts;
        updateScript = nix-update-script {
          attrPath = "rea-wabt";
          extraArgs = [
            "--flake"
            "--override-filename"
            "pkgs/tools/wabt/package.nix"
          ]
          ++ map (system: "--custom-dep=binaryReleases.${system}") (builtins.attrNames artifacts);
        };
      };
      meta = old.meta // {
        mainProgram = "wasm2wat";
      };
    }
  );
in
if !useRelease then
  source
else
  stdenvNoCC.mkDerivation (finalAttrs: {
    inherit (source) pname version;
    binaryRelease = finalAttrs.passthru.binaryReleases.${hostPlatform.system};
    nativeBuildInputs =
      lib.optional hostPlatform.isLinux autoPatchelfHook
      ++ lib.optional hostPlatform.isDarwin buildPackages.darwin.cctools;
    buildInputs = lib.optionals hostPlatform.isLinux [
      openssl
      (lib.getLib stdenv.cc.cc)
    ];
    dontUnpack = true;
    dontConfigure = true;
    dontBuild = true;
    dontStrip = true;
    installPhase = ''
      runHook preInstall
      mkdir "$out"
      tar -xf "$binaryRelease" --strip-components=1 -C "$out"
      runHook postInstall
    '';
    postInstall = lib.optionalString hostPlatform.isDarwin ''
      for tool in "$out"/bin/*; do
        if otool -L "$tool" | grep -q '/opt/homebrew/opt/openssl@3/lib/libcrypto.3.dylib'; then
          install_name_tool -change \
            /opt/homebrew/opt/openssl@3/lib/libcrypto.3.dylib \
            ${lib.getLib openssl}/lib/libcrypto.3.dylib "$tool"
        fi
      done
    '';
    passthru = source.passthru // {
      inherit (source) src;
      binDirectory = "${finalAttrs.finalPackage}/bin";
    };
    meta = source.meta // {
      sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
    };
  })
