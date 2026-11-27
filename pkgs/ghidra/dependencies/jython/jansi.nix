{
  lib,
  stdenv,
  fetchFromGitHub,
  fetchurl,
  jdk21,
  nix-update-script,
}:
let
  # Match the HawtJNI version used to generate the retained native 1.6 ABI
  generator = fetchurl {
    url = "https://repo.maven.apache.org/maven2/org/fusesource/hawtjni/hawtjni-generator/1.13/hawtjni-generator-1.13.jar";
    hash = "sha256-BfzuXYzMExKnRudgMXqKXEbwM5B8bveq2byHXzx9PJQ=";
  };
  runtime = fetchurl {
    url = "https://repo.maven.apache.org/maven2/org/fusesource/hawtjni/hawtjni-runtime/1.13/hawtjni-runtime-1.13.jar";
    hash = "sha256-zAI5/EIxSCq8dhM8BJxcJK24NVZ1HnQoxlhrx3t0KMY=";
  };
  nativeName = "libjansi.${if stdenv.hostPlatform.isDarwin then "jnilib" else "so"}";
in
stdenv.mkDerivation (finalAttrs: {
  pname = "ghidra-jansi-native";
  # Jython 2.7.4 embeds JLine 2.14.6 / Jansi 1.12, built against native 1.6
  # Native 1.8 initializes HAVE_TTYNAME, absent from those embedded Java classes
  version = "1.6";
  src = fetchFromGitHub {
    owner = "fusesource";
    repo = "jansi-native";
    rev = "jansi-native-${finalAttrs.version}";
    hash = "sha256-TP7blkOHPb4Df4OQZIcS8UQs/393gZAsRQ9QktW39ak=";
  };
  nativeBuildInputs = [ jdk21 ];
  strictDeps = true;
  dontConfigure = true;
  doCheck = false;
  doInstallCheck = false;
  buildPhase = ''
    runHook preBuild
    mkdir -p classes generated
    find src/main/java -name '*.java' -print | LC_ALL=C sort > sources
    javac --release 8 -cp ${runtime} -d classes @sources
    cp src/main/native-package/src/jansi.h generated/
    java -cp ${generator} org.fusesource.hawtjni.generator.HawtJNI \
      -n jansi -o generated -p org.fusesource.jansi.internal "classes:${runtime}"
    $CC -O2 -fPIC -shared \
      -I${jdk21.home}/include -I${jdk21.home}/include/${stdenv.hostPlatform.parsed.kernel.name} \
      -DJNI64 -DHAVE_UNISTD_H -DHAVE_STDLIB_H -DHAVE_STRINGS_H \
      -DHAVE_TERMIOS_H -DHAVE_ISATTY -DHAVE_TTYNAME -DHAVE_TTYSLOT \
      -DHAVE_OPENPTY -DHAVE_TCGETATTR -DHAVE_TCSETATTR -DHAVE_IOCTL \
      -include sys/ioctl.h \
      ${if stdenv.hostPlatform.isDarwin then "-DHAVE_JANSI_UTIL_H" else "-include pty.h -lutil"} \
      -Igenerated generated/*.c -o ${nativeName}
    runHook postBuild
  '';
  installPhase = ''
    runHook preInstall
    install -Dm755 ${nativeName} "$out/lib/${nativeName}"
    runHook postInstall
  '';
  passthru = {
    updateScript = nix-update-script {
      attrPath = "ghidra-jython.jansi";
      extraArgs = [
        "--flake"
        "--version-regex=jansi-native-(1[.]6)"
      ];
    };
    nativeDirectory = "lib";
    nativeLibraries = [ "lib/${nativeName}" ];
    library = "${finalAttrs.finalPackage}/lib/${nativeName}";
    deps = { inherit generator runtime; };
  };
  meta = {
    description = "Source-built Jansi JNI matching Jython's embedded JLine 2";
    homepage = "https://github.com/fusesource/jansi-native";
    license = with lib.licenses; [
      asl20
      epl10
    ];
    platforms = [
      "x86_64-linux"
      "aarch64-linux"
      "aarch64-darwin"
    ];
  };
})
