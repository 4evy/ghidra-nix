{
  lib,
  stdenv,
  fetchFromGitHub,
  cmake,
  jdk8,
  zulu8,
  unzip,
  zip,
  nix-update-script,
}:
let
  java = if stdenv.hostPlatform.isDarwin then zulu8 else jdk8;
  javaSystem = if stdenv.hostPlatform.isDarwin then "Mac" else "Linux";
  javaArch =
    {
      x86_64-linux = "amd64";
      aarch64-linux = "aarch64";
      aarch64-darwin = "arm64";
    }
    .${stdenv.hostPlatform.system};
  platform = if stdenv.hostPlatform.isDarwin then javaSystem else "${javaSystem}-${javaArch}";
  nativeLibraryName = "lib7-Zip-JBinding${stdenv.hostPlatform.extensions.sharedLibrary}";
in
stdenv.mkDerivation (finalAttrs: {
  pname = "sevenzipjbinding";
  version = "26.06-2.3";

  src = fetchFromGitHub {
    owner = "borisbrodski";
    repo = "sevenzipjbinding";
    rev = "Release-${finalAttrs.version}";
    hash = "sha256-P82WIgRnB5uIRwdgGMpWEj3kNf8iBiPzptfpOAB6DtY=";
  };

  strictDeps = true;
  doCheck = false;
  doInstallCheck = false;
  nativeBuildInputs = [
    cmake
    java
    unzip
    zip
  ];

  postPatch = ''
    # This target uses the default shared-library prefix, name, and suffix
    substituteInPlace CMakeLists.txt \
      --replace-fail 'cmake_policy(SET CMP0026 OLD)' \
        'SET(SEVENZIP_JBINDING_LIB_FILENAME "${nativeLibraryName}")' \
      --replace-fail '# TODO: Not allowed due to policy CMP0026' "" \
      --replace-fail 'GET_TARGET_PROPERTY(SEVENZIP_JBINDING_LIB 7-Zip-JBinding LOCATION)' "" \
      --replace-fail 'GET_FILENAME_COMPONENT(SEVENZIP_JBINDING_LIB_FILENAME "''${SEVENZIP_JBINDING_LIB}" NAME)' "" \
      --replace-fail 'STRING(RANDOM LENGTH 12 BUILD_REF)' \
        'SET(BUILD_REF "${finalAttrs.version}")' \
      --replace-fail 'STRING(TIMESTAMP DATE_TIME "%Y-%m-%d %H:%M:%SZ" UTC)' \
        'SET(DATE_TIME "1980-01-01 00:00:00Z")'
  '';

  cmakeFlags = [
    (lib.strings.cmakeFeature "CMAKE_POLICY_VERSION_MINIMUM" "3.5")
    (lib.strings.cmakeFeature "CMAKE_CXX_STANDARD" "11")
    (lib.strings.cmakeBool "BUILD_TESTING" false)
    (lib.strings.cmakeFeature "JAVA_SYSTEM" javaSystem)
    (lib.strings.cmakeFeature "JAVA_ARCH" javaArch)
    # FindJavaExtended relies on untyped cache entries to replace its reset
    # normal variables when it sets their cache types during JNI discovery
    "-DJAVA_JDK=${java.home}"
    "-DJAVA_INCLUDE_PATH=${java.home}/include"
    "-DJAVA_INCLUDE_PATH2=${java.home}/include/${stdenv.hostPlatform.parsed.kernel.name}"
  ]
  ++ lib.lists.optionals stdenv.hostPlatform.isDarwin [
    # Apple's Clang uses the system libc++, not GCC's static runtime flags
    (lib.strings.cmakeBool "STATIC_BUILD" false)
  ]
  ++ lib.lists.optionals (stdenv.cc.isGNU && lib.versionAtLeast stdenv.cc.version "16") [
    # GCC 16's multi-target speculation references unused frontend callbacks
    # whose implementations are intentionally excluded from this JNI build
    (lib.strings.cmakeFeature "CMAKE_CXX_FLAGS" "--param=max-devirt-targets=1")
  ];

  # The upstream install target also generates its website and documentation
  installPhase = ''
    runHook preInstall

    mkdir -p "$out/share/java" "$out/lib/sevenzipjbinding/${platform}"
    cp ${platform}/* "$out/lib/sevenzipjbinding/${platform}/"

    nativeJarRoot="$NIX_BUILD_TOP/sevenzip-native-jar"
    apiJarRoot="$NIX_BUILD_TOP/sevenzip-api-jar"
    mkdir -p "$nativeJarRoot/META-INF" "$apiJarRoot"
    cp MANIFEST.MF "$nativeJarRoot/META-INF/MANIFEST.MF"
    cp sevenzipjbinding-platforms.properties "$nativeJarRoot/"
    unzip -q jbinding-java/sevenzipjbinding.jar -d "$apiJarRoot"

    runHook postInstall
  '';

  # Hash and archive the installed library after stripping and platform fixups
  # Both JARs need fixed entry timestamps, not just a deterministic manifest
  postFixup = ''
    nativeDir="$out/lib/sevenzipjbinding/${platform}"
    nativeHash=$(sha1sum "$nativeDir/${nativeLibraryName}" | cut -d ' ' -f 1)
    # Distinct builds must not overwrite one another's extracted JNI library
    printf 'build.ref=%s\n\nlib.1.name=${nativeLibraryName}\nlib.1.hash=%s\n' \
      "$nativeHash" "$nativeHash" > "$nativeDir/sevenzipjbinding-lib.properties"
    cp -R "$nativeDir" "$nativeJarRoot/${platform}"

    packJar() {
      local root="$1" destination="$2"
      find "$root" -exec touch -h -t 198001010000 '{}' +
      (
        cd "$root"
        find . -type f -print | LC_ALL=C sort | zip -q -X "$destination" -@
      )
    }
    packJar "$nativeJarRoot" "$out/share/java/sevenzipjbinding.jar"
    packJar "$apiJarRoot" "$out/share/java/sevenzipjbinding-api.jar"
  '';

  passthru = {
    inherit platform;
    updateScript = nix-update-script {
      attrPath = "sevenzipjbinding";
      extraArgs = [
        "--flake"
        "--version-regex=Release-(.*)"
      ];
    };
    jar = "share/java/sevenzipjbinding.jar";
    apiJar = "share/java/sevenzipjbinding-api.jar";
    nativeDirectory = "lib/sevenzipjbinding/${platform}";
    nativeLibraries = [ "${finalAttrs.passthru.nativeDirectory}/${nativeLibraryName}" ];
    deps = {
      jdk = java;
    };
  };

  meta = {
    description = "Java bindings and host-native library for 7-Zip";
    homepage = "https://sevenzipjbind.sourceforge.net/";
    license = lib.licenses.lgpl21Plus;
    platforms = [
      "x86_64-linux"
      "aarch64-linux"
      "aarch64-darwin"
    ];
  };
})
