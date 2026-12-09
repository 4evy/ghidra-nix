{
  lib,
  stdenvNoCC,
  aapt,
  fetchurl,
  callPackage,
  jdk17,
  makeWrapper,
  nix-update-script,
  unzip,
  zip,
}:
let
  aapt2Source = callPackage ./aapt/package.nix { };
  hostPlatform = stdenvNoCC.hostPlatform;
  aapt2 =
    if lib.meta.availableOn hostPlatform aapt then
      aapt
    else if hostPlatform.system == "aarch64-linux" then
      callPackage ./aapt/linux-arm64.nix { }
    else
      aapt2Source;
in
stdenvNoCC.mkDerivation (finalAttrs: {
  pname = "apktool";
  version = "3.0.3";

  src = fetchurl {
    url = "https://github.com/iBotPeaches/Apktool/releases/download/v${finalAttrs.version}/apktool_${finalAttrs.version}.jar";
    hash = "sha256-2/kwsHbGub4I1XxEnKzvw73Wtx69WbMGb8Dh9bFPlCM=";
  };

  sourceRoot = ".";
  unpackPhase = ''
    runHook preUnpack
    install -Dm644 ${finalAttrs.passthru.aaptManagerSource} \
      brut.apktool/apktool-lib/src/main/java/brut/androlib/res/AaptManager.java
    runHook postUnpack
  '';

  patches = [ ./aapt/store.patch ];
  postPatch = ''
    substituteInPlace brut.apktool/apktool-lib/src/main/java/brut/androlib/res/AaptManager.java \
      --replace-fail '@aapt2@' '${lib.meta.getExe aapt2}'
  '';
  nativeBuildInputs = [
    jdk17
    makeWrapper
    unzip
    zip
  ];
  dontConfigure = true;

  # Recompile only the class that selects the host resource compiler
  buildPhase = ''
    runHook preBuild
    javac --release 8 -encoding UTF-8 -cp "$src" -d classes \
      brut.apktool/apktool-lib/src/main/java/brut/androlib/res/AaptManager.java
    runHook postBuild
  '';
  installPhase = ''
    runHook preInstall
    install -Dm444 ${finalAttrs.passthru.licenseFile} "$out/share/licenses/apktool/LICENSE"
    mkdir -p "$out/share/java" "$out/share/licenses/apktool/smali"
    unzip -p "$src" LICENSE > "$out/share/licenses/apktool/smali/LICENSE"

    jar="$out/share/java/apktool.jar"
    zip -qd "$src" 'prebuilt/*/aapt2*' --out "$jar"
    (
      cd classes
      class=brut/androlib/res/AaptManager.class
      touch -t 198001010000 "$class"
      # Leave the store path in the class visible to Nix's reference scanner
      zip -0qX "$jar" "$class"
    )
    makeWrapper ${lib.meta.getExe' jdk17 "java"} "$out/bin/apktool" \
      --add-flags '-Xmx1024M' \
      --add-flags '-Dfile.encoding=utf-8' \
      --add-flags '-Djdk.util.zip.disableZip64ExtraFieldValidation=true' \
      --add-flags '-Djdk.nio.zipfs.allowDotZipEntry=true' \
      --add-flags "-jar $out/share/java/apktool.jar"
    runHook postInstall
  '';

  passthru = {
    inherit aapt2 aapt2Source;
    jar = "${finalAttrs.finalPackage}/share/java/apktool.jar";
    aaptManagerSource = fetchurl {
      url = "https://raw.githubusercontent.com/iBotPeaches/Apktool/v${finalAttrs.version}/brut.apktool/apktool-lib/src/main/java/brut/androlib/res/AaptManager.java";
      hash = "sha256-PgimPc94UkQGSK3g6a49mA7cfRYSRyk9ObXuLtmHKIY=";
    };
    licenseFile = fetchurl {
      url = "https://raw.githubusercontent.com/iBotPeaches/Apktool/v${finalAttrs.version}/LICENSE.md";
      hash = "sha256-xJxT/ceeEUOhiS63MztZXuzb5AYj5yvjJSZ9soy3IRQ=";
    };
    updateScript = nix-update-script {
      attrPath = "apktool-source";
      extraArgs = [
        "--flake"
        "--override-filename"
        "pkgs/tools/apktool/package.nix"
        "--subpackage"
        "aaptManagerSource"
        "--subpackage"
        "licenseFile"
      ];
    };
  };
  meta = {
    description = "Android APK decoder and rebuilder";
    homepage = "https://apktool.org";
    changelog = "https://github.com/iBotPeaches/Apktool/releases/tag/v${finalAttrs.version}";
    license = with lib.licenses; [
      asl20
      bsd3
    ];
    sourceProvenance = with lib.sourceTypes; [
      fromSource
      binaryBytecode
    ];
    mainProgram = "apktool";
    platforms = lib.systems.doubles.unix;
  };
})
