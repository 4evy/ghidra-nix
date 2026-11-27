{
  lib,
  stdenv,
  buildJniJar,
  fetchFromGitHub,
  jdk21,
  rcodesign,
  libffi,
  libX11,
  pkg-config,
  nix-update-script,
  xmlstarlet,
}:
let
  buildJar = buildJniJar {
    inherit stdenv rcodesign;
    jdk = jdk21;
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
  src = fetchFromGitHub {
    owner = "java-native-access";
    repo = "jna";
    rev = finalAttrs.version;
    hash = "sha256-+q/IM4m+sA4DP8gazIjvpm8nEWCMVnl7GZvmQcG7pog=";
  };
  nativeBuildInputs = [
    pkg-config
    xmlstarlet
  ];
  buildInputs = [ libffi ] ++ lib.lists.optionals stdenv.hostPlatform.isLinux [ libX11 ];
  strictDeps = true;
  dontConfigure = true;
  doCheck = false;
  doInstallCheck = false;

  postPatch = ''
    # Keep Java and JNI metadata paired with the selected upstream release
    nativeVersion=$(xmlstarlet sel -t \
      -v '/project/property[@name="jni.major"]/@value' -o . \
      -v '/project/property[@name="jni.minor"]/@value' -o . \
      -v '/project/property[@name="jni.revision"]/@value' common.xml)
    nativeChecksum=$(xmlstarlet sel -t \
      -v '/project/property[@name="jni.md5"]/@value' common.xml)
    rm -r dist lib/native
    substituteInPlace src/com/sun/jna/Version.java \
      --replace-fail 'VERSION = "TEMPLATE"' 'VERSION = "${finalAttrs.version}"' \
      --replace-fail 'VERSION_NATIVE = "TEMPLATE"' "VERSION_NATIVE = \"$nativeVersion\""
  '';
  buildPhase = ''
    runHook preBuild
    mkdir -p classes platform-classes headers
    find src -name '*.java' -print | LC_ALL=C sort > sources
    javac --release 8 -encoding UTF-8 -h headers -d classes @sources
    find contrib/platform/src -name '*.java' -print | LC_ALL=C sort > platform-sources
    javac --release 8 -encoding UTF-8 -cp classes -d platform-classes @platform-sources
    $CC -O2 -fPIC -shared \
      -I${jdk21.home}/include -I${jdk21.home}/include/${stdenv.hostPlatform.parsed.kernel.name} \
      -Iheaders $(pkg-config --cflags libffi) \
      -DHAVE_PROTECTION -DFFI_MMAP_EXEC_WRIT -DUSE_DEFAULT_LIBNAME_ENCODING \
      -DJNA_JNI_VERSION="\"$nativeVersion\"" -DCHECKSUM="\"$nativeChecksum\"" \
      native/dispatch.c native/callback.c $(pkg-config --libs libffi) \
      ${lib.strings.optionalString stdenv.hostPlatform.isDarwin "-DNO_JAWT -DTARGET_RT_MAC_CFM=0 -framework Foundation"} \
      -o ${nativeName}
    runHook postBuild
  '';
  postFixup = ''
    jar --create --date=1980-01-01T00:00:02Z --file "$out/share/java/jna-platform.jar" -C platform-classes .
  '';
  passthru = {
    updateScript = nix-update-script {
      attrPath = "ghidra-jna";
      extraArgs = [ "--flake" ];
    };
    jar = "share/java/${finalAttrs.jarName}";
    platformJar = "share/java/jna-platform.jar";
    nativeDirectory = "lib";
    nativeLibraries = [ "lib/${nativeName}" ];
    inherit resourcePlatform;
    deps = {
      jdk = jdk21;
      ffi = libffi;
    }
    // lib.attrsets.optionalAttrs stdenv.hostPlatform.isLinux {
      x11 = libX11;
    };
  };
  meta = {
    description = "Source-built JNA API and host-native dispatch library for Ghidra";
    homepage = "https://github.com/java-native-access/jna";
    license = with lib.licenses; [
      lgpl21
      asl20
    ];
    platforms = [
      "x86_64-linux"
      "aarch64-linux"
      "aarch64-darwin"
    ];
  };
})
