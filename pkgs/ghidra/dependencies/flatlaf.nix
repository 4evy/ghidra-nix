{
  lib,
  stdenv,
  buildJniJar,
  fetchurl,
  jdk25,
  rcodesign,
  libX11,
  gtk3,
  patchelf,
  unzip,
  nix-update-script,
}:
let
  buildJar = buildJniJar {
    inherit stdenv rcodesign;
    jdk = jdk25;
  };
  nativePlatform =
    if stdenv.hostPlatform.isDarwin then
      "macos-arm64"
    else
      "linux-${if stdenv.hostPlatform.isAarch64 then "arm64" else "x86_64"}";
  nativeName = "libflatlaf-${nativePlatform}${stdenv.hostPlatform.extensions.sharedLibrary}";
  runtimePath = "${jdk25.home}/lib:${
    lib.makeLibraryPath [
      gtk3
      stdenv.cc.cc
      stdenv.cc.libc
    ]
  }";
in
buildJar (finalAttrs: {
  pname = "ghidra-flatlaf";
  version = "3.8";
  nativeLibrary = nativeName;
  jarName = "flatlaf.jar";
  resourceDirectory = "com/formdev/flatlaf/natives";
  jarManifest = "MANIFEST.MF";
  src = fetchurl {
    url = "https://repo.maven.apache.org/maven2/com/formdev/flatlaf/${finalAttrs.version}/flatlaf-${finalAttrs.version}.jar";
    hash = "sha256-jYSJ3ua5USpmm+dnD9LQEPan3PsjtiIynOPGH4Up52s=";
  };
  nativeBuildInputs = [ unzip ] ++ lib.optionals stdenv.hostPlatform.isLinux [ patchelf ];
  strictDeps = true;
  dontUnpack = true;
  dontConfigure = true;
  buildPhase = ''
    runHook preBuild
    unzip -p "$src" '${finalAttrs.resourceDirectory}/${nativeName}' > "${nativeName}"
    unzip -q "$src" -d classes -x META-INF/MANIFEST.MF '${finalAttrs.resourceDirectory}/*'
    unzip -p "$src" META-INF/MANIFEST.MF > MANIFEST.MF
    ${
      if stdenv.hostPlatform.isLinux then
        ''
          patchelf --set-rpath '${runtimePath}' "${nativeName}"
        ''
      else
        ''
          ${stdenv.cc.targetPrefix}install_name_tool -id "@loader_path/${nativeName}" "${nativeName}"
        ''
    }
    runHook postBuild
  '';
  passthru = {
    updateScript = nix-update-script {
      attrPath = "ghidra-flatlaf";
      extraArgs = [
        "--flake"
        "--url=https://github.com/JFormDesigner/FlatLaf"
        "--override-filename=pkgs/ghidra/dependencies/flatlaf.nix"
      ];
    };
    jar = "share/java/${finalAttrs.jarName}";
    nativeDirectory = "lib";
    nativeLibraries = [ "lib/${nativeName}" ];
    inherit nativePlatform;
    deps = {
      jdk = jdk25;
    }
    // lib.attrsets.optionalAttrs stdenv.hostPlatform.isLinux {
      x11 = libX11;
      gtk = gtk3;
    };
  };
  meta = {
    description = "FlatLaf and host-native window integration for Ghidra";
    homepage = "https://github.com/JFormDesigner/FlatLaf";
    license = lib.licenses.asl20;
    sourceProvenance = with lib.sourceTypes; [
      binaryBytecode
      binaryNativeCode
    ];
    platforms = [
      "x86_64-linux"
      "aarch64-linux"
      "aarch64-darwin"
    ];
  };
})
