{
  lib,
  stdenv,
  buildJniJar,
  fetchFromGitHub,
  jdk25,
  rcodesign,
  libX11,
  gtk3,
  pkg-config,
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
in
buildJar (finalAttrs: {
  pname = "ghidra-flatlaf";
  version = "3.8";
  nativeLibrary = nativeName;
  jarName = "flatlaf.jar";
  resourceDirectory = "com/formdev/flatlaf/natives";
  jarManifest = "MANIFEST.MF";
  src = fetchFromGitHub {
    owner = "JFormDesigner";
    repo = "FlatLaf";
    rev = finalAttrs.version;
    hash = "sha256-JdkJjCO0bKBfib5nDs44rxq2ZdAOI9n7rYLZ6/R1tnk=";
  };
  nativeBuildInputs = lib.lists.optionals stdenv.hostPlatform.isLinux [ pkg-config ];
  buildInputs = lib.lists.optionals stdenv.hostPlatform.isLinux [
    libX11
    gtk3
  ];
  strictDeps = true;
  dontConfigure = true;
  doCheck = false;
  doInstallCheck = false;

  postPatch = ''
    rm -r flatlaf-core/src/main/resources/com/formdev/flatlaf/natives
  '';
  buildPhase = ''
    runHook preBuild
    mkdir -p classes headers
    find flatlaf-core/src/main/java -name '*.java' -print | LC_ALL=C sort > sources
    javac --release 8 -encoding UTF-8 -h headers -d classes @sources
    cp -r flatlaf-core/src/main/resources/. classes/
    mkdir -p classes/META-INF/versions/9
    find flatlaf-core/src/main/java9 -name '*.java' -print | LC_ALL=C sort > java9-sources
    javac --release 9 -encoding UTF-8 -cp classes -d classes/META-INF/versions/9 @java9-sources
    $CXX -O2 -fPIC -shared \
      -I${jdk25.home}/include -I${jdk25.home}/include/${stdenv.hostPlatform.parsed.kernel.name} \
      -Iheaders \
      ${
        if stdenv.hostPlatform.isDarwin then
          ''
            -Iflatlaf-natives/flatlaf-natives-macos/src/main/headers \
            flatlaf-natives/flatlaf-natives-macos/src/main/objcpp/*.mm \
            -lobjc -framework Cocoa \
          ''
        else
          ''
            -Iflatlaf-natives/flatlaf-natives-linux/src/main/headers \
            $(pkg-config --cflags gtk+-3.0) \
            flatlaf-natives/flatlaf-natives-linux/src/main/cpp/*.cpp \
            -L${jdk25.home}/lib -ljawt -lX11 $(pkg-config --libs gtk+-3.0) \
          ''
      } \
      -o ${nativeName}
    printf 'Manifest-Version: 1.0\nMulti-Release: true\nImplementation-Version: ${finalAttrs.version}\n\n' > MANIFEST.MF
    runHook postBuild
  '';
  passthru = {
    updateScript = nix-update-script {
      attrPath = "ghidra-flatlaf";
      extraArgs = [ "--flake" ];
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
    description = "Source-built FlatLaf and host-native window integration for Ghidra";
    homepage = "https://github.com/JFormDesigner/FlatLaf";
    license = lib.licenses.asl20;
    platforms = [
      "x86_64-linux"
      "aarch64-linux"
      "aarch64-darwin"
    ];
  };
})
