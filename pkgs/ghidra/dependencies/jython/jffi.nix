{
  lib,
  stdenv,
  fetchFromGitHub,
  jdk21,
  jffi,
  nix-update-script,
}:
(jffi.override { jdk = jdk21; }).overrideAttrs (
  finalAttrs: previousAttrs: {
    pname = "ghidra-jffi";
    version = "1.4.7";
    src = fetchFromGitHub {
      owner = "jnr";
      repo = "jffi";
      rev = "jffi-${finalAttrs.version}";
      hash = "sha256-VmL1TydJOrbgosSyh2FK7h3pe5NSjOqCnzbbTlXbGhA=";
    };
    # Both this release and Jython's embedded 1.3.13 use the native ABI 1.2.8
    env = previousAttrs.env // {
      JAVA_HOME = jdk21.home;
    };
    strictDeps = true;
    dontConfigure = true;
    doCheck = false;
    doInstallCheck = false;
    postPatch = ''
      rm -r archive
      mkdir archive
    ''
    + lib.strings.optionalString stdenv.hostPlatform.isDarwin ''
      substituteInPlace jni/GNUmakefile \
        --replace-fail 'export MACOSX_DEPLOYMENT_TARGET=10.4' 'export MACOSX_DEPLOYMENT_TARGET=11.0' \
        --replace-fail 'ARCHES = x86_64 arm64' 'ARCHES = arm64' \
        --replace-fail 'CC = $(XCODE)/usr/bin/gcc' 'CC = cc' \
        --replace-fail 'MACSDK ?= $(shell xcrun --sdk macosx --show-sdk-path)' 'MACSDK = $(SDKROOT)' \
        --replace-fail '-mmacosx-version-min=10.6' '-mmacosx-version-min=11.0' \
        --replace-fail 'codesign -s - $@' '# Nix signs the installed library after fixup'
    '';
    postInstall = (previousAttrs.postInstall or "") + ''
      mkdir -p "$out/lib"
      cp build/jni/libjffi-1.2.${if stdenv.hostPlatform.isDarwin then "jnilib" else "so"} "$out/lib/"
    '';
    passthru = (previousAttrs.passthru or { }) // {
      updateScript = nix-update-script {
        attrPath = "ghidra-jython.jffi";
        extraArgs = [
          "--flake"
          "--version-regex=jffi-(.*)"
          "--override-filename=pkgs/ghidra/dependencies/jython/jffi.nix"
        ];
      };
      nativeDirectory = "lib";
      nativeLibraries = [ "lib/libjffi-1.2.${if stdenv.hostPlatform.isDarwin then "jnilib" else "so"}" ];
      library = "${finalAttrs.finalPackage}/${builtins.head finalAttrs.passthru.nativeLibraries}";
      deps = {
        jdk = jdk21;
      };
    };
    meta = previousAttrs.meta // {
      broken = false;
      description = "Source-built JFFI JNI library matching Ghidra's Jython";
      platforms = [
        "x86_64-linux"
        "aarch64-linux"
        "aarch64-darwin"
      ];
    };
  }
)
