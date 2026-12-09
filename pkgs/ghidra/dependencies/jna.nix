{
  lib,
  stdenv,
  stdenvNoCC,
  buildJniJar,
  fetchurl,
  jdk25,
  rcodesign,
  libffi,
  libX11,
  patchelf,
  unzip,
  nix-update-script,
}:
let
  buildJar = buildJniJar {
    inherit rcodesign;
    stdenv = stdenvNoCC;
    jdk = jdk25;
  };
  resourcePlatform =
    {
      x86_64-linux = "linux-x86-64";
      aarch64-linux = "linux-aarch64";
      aarch64-darwin = "darwin-aarch64";
    }
    .${stdenv.hostPlatform.system};
  nativeName = "libjnidispatch${if stdenv.hostPlatform.isDarwin then ".jnilib" else ".so"}";
in
buildJar (finalAttrs: {
  pname = "ghidra-jna";
  version = "5.19.1";
  nativeLibrary = nativeName;
  jarName = "jna.jar";
  resourceDirectory = "com/sun/jna/${resourcePlatform}";
  jarManifest = "MANIFEST.MF";
  src = fetchurl {
    url = "https://repo.maven.apache.org/maven2/net/java/dev/jna/jna/${finalAttrs.version}/jna-${finalAttrs.version}.jar";
    hash = "sha256-T7FB3Y72sFhf/O6kvElgL7xjEvqXfixIh5TqPmqv7K4=";
  };
  nativeBuildInputs = [ unzip ] ++ lib.optionals stdenv.hostPlatform.isLinux [ patchelf ];
  strictDeps = true;
  dontUnpack = true;
  dontConfigure = true;

  buildPhase = ''
    runHook preBuild
    unzip -p "$src" '${finalAttrs.resourceDirectory}/${nativeName}' > "${nativeName}"
    # Keep upstream classes, but not the native payloads or their OSGi manifest entry
    unzip -q "$src" -d classes -x META-INF/MANIFEST.MF 'com/sun/jna/*/libjnidispatch.*' 'com/sun/jna/*/jnidispatch.dll'
    unzip -p "$src" META-INF/MANIFEST.MF |
      awk '/^Bundle-NativeCode:/ { skip = 1; next } !/^ / { skip = 0 } !skip' > MANIFEST.MF
    ${lib.optionalString stdenv.hostPlatform.isLinux ''
      patchelf --set-rpath '${lib.makeLibraryPath [ stdenv.cc.libc ]}' "${nativeName}"
    ''}
    runHook postBuild
  '';
  postFixup = ''
    install -m444 "${finalAttrs.passthru.platformSrc}" "$out/${finalAttrs.passthru.platformJar}"
  '';
  passthru = {
    platformSrc = fetchurl {
      url = "https://repo.maven.apache.org/maven2/net/java/dev/jna/jna-platform/${finalAttrs.version}/jna-platform-${finalAttrs.version}.jar";
      hash = "sha256-Ozhk9bRJ6cPCSxaGFSS2IrCGVj9E4M2DhMjvxaYFL4I=";
    };
    updateScript = nix-update-script {
      attrPath = "ghidra-jna";
      extraArgs = [
        "--flake"
        "--url=https://github.com/java-native-access/jna"
        "--custom-dep=platformSrc"
        "--override-filename=pkgs/ghidra/dependencies/jna.nix"
      ];
    };
    jar = "share/java/${finalAttrs.jarName}";
    platformJar = "share/java/jna-platform.jar";
    nativeDirectory = "lib";
    nativeLibraries = [ "lib/${nativeName}" ];
    inherit resourcePlatform;
    deps = {
      jdk = jdk25;
      ffi = libffi;
    }
    // lib.attrsets.optionalAttrs stdenv.hostPlatform.isLinux {
      x11 = libX11;
    };
  };
  meta = {
    description = "JNA API and host-native dispatch library for Ghidra";
    homepage = "https://github.com/java-native-access/jna";
    license = with lib.licenses; [
      lgpl21
      asl20
    ];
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
