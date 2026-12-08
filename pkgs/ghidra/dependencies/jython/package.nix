{
  lib,
  stdenvNoCC,
  callPackage,
  fetchurl,
  python315,
  nix-update-script,
}:
let
  jffi = callPackage ./jffi.nix { };
  jansi = callPackage ./jansi.nix { };
  jffiPlatform =
    if stdenvNoCC.hostPlatform.isDarwin then
      "Darwin"
    else
      "${stdenvNoCC.hostPlatform.uname.processor}-Linux";
  jansiPlatform = if stdenvNoCC.hostPlatform.isDarwin then "osx" else "linux64";
  suffix = if stdenvNoCC.hostPlatform.isDarwin then "jnilib" else "so";
in
stdenvNoCC.mkDerivation (finalAttrs: {
  pname = "ghidra-jython";
  version = "2.7.5";
  src = fetchurl {
    url = "https://repo.maven.apache.org/maven2/org/python/jython-standalone/${finalAttrs.version}/jython-standalone-${finalAttrs.version}.jar";
    hash = "sha256-gjVSU6fyn11gCAEcl4xM7O0wqvg5Ewq0OJLRvey1iIw=";
  };
  dontUnpack = true;
  nativeBuildInputs = [ python315 ];
  doCheck = false;
  doInstallCheck = false;
  buildPhase = ''
    runHook preBuild
    ${python315.interpreter} ${./sanitize.py} ${finalAttrs.src} jython.jar \
      ${jffi.library} jni/${jffiPlatform}/libjffi-1.2.${suffix} \
      ${jansi.library} META-INF/native/${jansiPlatform}/libjansi.${suffix}
    runHook postBuild
  '';
  installPhase = ''
    runHook preInstall
    install -Dm444 jython.jar "$out/share/java/jython-standalone-${finalAttrs.version}.jar"
    # The JAR compresses native store references, so retain their closures
    mkdir -p "$out/nix-support"
    printf '%s\n' ${jffi} ${jansi} > "$out/nix-support/native-inputs"
    runHook postInstall
  '';
  passthru = {
    inherit jffi jansi;
    updateScript = nix-update-script {
      attrPath = "ghidra-jython";
      extraArgs = [
        "--flake"
        "--url=https://github.com/jython/jython"
        "--version-regex=v(2[.]7[.][0-9]+)"
      ];
    };
    jar = "share/java/jython-standalone-${finalAttrs.version}.jar";
    nativeInputs = [
      jffi
      jansi
    ];
    deps = { inherit jffi jansi; };
  };
  meta = {
    description = "Jython with source-built host JNI libraries and no foreign native payloads";
    homepage = "https://www.jython.org";
    license = lib.licenses.psfl;
    sourceProvenance = with lib.sourceTypes; [
      fromSource
      binaryBytecode
    ];
    platforms = [
      "x86_64-linux"
      "aarch64-linux"
      "aarch64-darwin"
    ];
  };
})
