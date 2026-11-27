{
  lib,
  stdenvNoCC,
  buildPackages,
  fetchzip,
  fetchurl,
  linkFarm,
  callPackage,
  jdk17,
  makeWrapper,
}:
let
  inherit (buildPackages) python315;
  updaters = callPackage ./update { };
  aapt2 = callPackage ./aapt/package.nix { };
  smali =
    (fetchzip {
      url = "https://github.com/iBotPeaches/smali/archive/b6365a84f4.tar.gz";
      hash = "sha256-UvnvCBnCgriNGZpvkvZsvqQohS+TN+gJtvMPGtMBLPU=";
    }).overrideAttrs
      (old: {
        passthru = (old.passthru or { }) // {
          inherit (updaters) updateScript;
        };
      });
  dependencySpecs = builtins.fromJSON (builtins.readFile ./deps.json);
  dependencies = lib.attrsets.mapAttrs (
    _: spec:
    (fetchurl spec).overrideAttrs (old: {
      passthru = (old.passthru or { }) // {
        inherit (updaters) updateScript;
      };
    })
  ) dependencySpecs;
  dependencyCache =
    (linkFarm "apktool-maven-support" (
      lib.attrsets.mapAttrsToList (name: path: {
        name = "${name}.jar";
        inherit path;
      }) dependencies
    )).overrideAttrs
      (old: {
        passthru = (old.passthru or { }) // {
          inherit (updaters) updateScript;
        };
      });
  runtimeDependencies = lib.attrsets.filterAttrs (
    name: _:
    !(builtins.elem name [
      "antlr-generator"
      "ST4"
      "jflex"
      "java-cup-runtime"
    ])
  ) dependencies;
in
stdenvNoCC.mkDerivation (finalAttrs: {
  pname = "apktool";
  version = "3.0.3";

  src =
    (fetchzip {
      url = "https://github.com/iBotPeaches/Apktool/archive/refs/tags/v${finalAttrs.version}.tar.gz";
      hash = "sha256-orh+33/AL01eoctk7aO+jh0ypST5TcnJ+9wBBsDWzns=";
    }).overrideAttrs
      (old: {
        passthru = (old.passthru or { }) // {
          inherit (updaters) updateScript;
        };
      });
  patches = [ ./aapt/store.patch ];
  postPatch = ''
    substituteInPlace brut.apktool/apktool-lib/src/main/java/brut/androlib/res/AaptManager.java \
      --replace-fail '@aapt2@' '${lib.meta.getExe aapt2}'
  '';
  nativeBuildInputs = [
    jdk17
    makeWrapper
    python315
  ];
  dontConfigure = true;

  # javac compiles APKtool, smali, baksmali and dexlib2 from pinned sources
  # The fixed Maven cache contains only support libraries and parser generators
  buildPhase = ''
    runHook preBuild
    ${lib.meta.getExe python315} ${./build.py} ${smali} ${dependencyCache} ${finalAttrs.version}
    runHook postBuild
  '';
  installPhase = ''
    runHook preInstall
    install -Dm444 apktool.jar "$out/share/java/apktool.jar"
    # The direct javac build bypasses smali's JAR license inclusion
    install -Dm444 LICENSE.md "$out/share/licenses/apktool/LICENSE"
    install -Dm444 ${smali}/LICENSE "$out/share/licenses/apktool/smali/LICENSE"
    mkdir -p "$out/share/java/support"
    ${lib.strings.concatStringsSep "\n" (
      lib.attrsets.mapAttrsToList (
        name: path: ''ln -s ${path} "$out/share/java/support/${name}.jar"''
      ) runtimeDependencies
    )}
    makeWrapper ${lib.meta.getExe' jdk17 "java"} "$out/bin/apktool" \
      --add-flags '-Xmx1024M' \
      --add-flags '-Dfile.encoding=utf-8' \
      --add-flags '-Djdk.util.zip.disableZip64ExtraFieldValidation=true' \
      --add-flags '-Djdk.nio.zipfs.allowDotZipEntry=true' \
      --add-flags "-cp $out/share/java/apktool.jar:$out/share/java/support/*" \
      --add-flags brut.apktool.Main
    runHook postInstall
  '';

  passthru = {
    inherit dependencies runtimeDependencies dependencySpecs;
    jar = "${finalAttrs.finalPackage}/share/java/apktool.jar";
    dependencyManifest = ./deps.json;
    buildScript = ./build.py;
    inherit (updaters) updateScript dependencyRecorder;
    inherit aapt2 dependencyCache;
    smaliSource = smali;
  };
  meta = {
    description = "Android APK decoder and rebuilder compiled from source";
    homepage = "https://apktool.org";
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
