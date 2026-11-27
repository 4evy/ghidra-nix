{
  lib,
  stdenv,
  fetchFromGitHub,
  z3,
  fixDarwinDylibNames,
  jdk21,
  patchelf,
  nix-update-script,
}:
let
  sharedLibrary = stdenv.hostPlatform.extensions.sharedLibrary;
in
(z3.override {
  javaBindings = true;
  pythonBindings = false;
  ocamlBindings = false;
  jdk = jdk21;
}).overrideAttrs
  (
    finalAttrs: previousAttrs: {
      version = "5.4.1";

      src = fetchFromGitHub {
        owner = "Z3Prover";
        repo = "z3";
        rev = "z3-${finalAttrs.version}";
        hash = "sha256-wac7ZB8HOFxcw5fdOfWu8wiMHFQ/z+dLMJE4Q32xbsI=";
      };

      strictDeps = true;
      doCheck = false;
      doInstallCheck = false;

      # Keep the single-output layout consumed by the extension staging
      outputs = [ "out" ];
      nativeBuildInputs =
        (
          if stdenv.hostPlatform.isDarwin then
            lib.lists.remove fixDarwinDylibNames previousAttrs.nativeBuildInputs
          else
            previousAttrs.nativeBuildInputs
        )
        ++ lib.lists.optionals stdenv.hostPlatform.isLinux [ patchelf ];

      JAVA_HOME = jdk21.home;

      postPatch = previousAttrs.postPatch + ''
        # Ghidra copies two unversioned libraries, without SONAME symlink aliases
        substituteInPlace src/CMakeLists.txt \
          --replace-fail 'VERSION ''${Z3_VERSION}' 'OUTPUT_NAME z3' \
          --replace-fail 'SOVERSION ''${Z3_VERSION_MAJOR}.''${Z3_VERSION_MINOR}' ""
      '';

      cmakeFlags =
        lib.lists.filter (flag: !lib.strings.hasPrefix "-DZ3_JAVA_" flag) previousAttrs.cmakeFlags
        ++ [
          (lib.strings.cmakeBool "Z3_BUILD_DOTNET_BINDINGS" false)
          (lib.strings.cmakeBool "Z3_BUILD_EXECUTABLE" false)
          (lib.strings.cmakeBool "Z3_BUILD_DOCUMENTATION" false)
          (lib.strings.cmakeBool "Z3_INCLUDE_GIT_HASH" false)
          (lib.strings.cmakeBool "Z3_INCLUDE_GIT_DESCRIBE" false)
          (lib.strings.cmakeBool "CMAKE_INSTALL_RPATH_USE_LINK_PATH" true)
          (lib.strings.cmakeFeature "Z3_JAVA_JNI_LIB_INSTALLDIR" "lib")
          (lib.strings.cmakeFeature "Z3_JAVA_JAR_INSTALLDIR" "share/java")
        ]
        ++ lib.lists.optionals stdenv.hostPlatform.isDarwin [
          # JNI must resolve its sibling after both libraries enter an extension ZIP
          (lib.strings.cmakeFeature "CMAKE_INSTALL_NAME_DIR" "@loader_path")
        ];

      # Keep compiler runtime paths, but resolve libz3 beside the copied JNI library
      # Run after the standard ELF RPATH shrinking hook
      postFixup = lib.strings.optionalString stdenv.hostPlatform.isLinux ''
        for library in "$out/lib/libz3.so" "$out/lib/libz3java.so"; do
          existingRpath=$(patchelf --print-rpath "$library")
          patchelf --set-rpath '$ORIGIN'"''${existingRpath:+:$existingRpath}" "$library"
        done
      '';

      passthru = previousAttrs.passthru // {
        updateScript = nix-update-script {
          attrPath = "ghidra-z3";
          extraArgs = [
            "--flake"
            "--version-regex=z3-(.*)"
            "--override-filename=pkgs/ghidra/dependencies/z3.nix"
          ];
        };
        jar = "share/java/com.microsoft.z3.jar";
        nativeDirectory = "lib";
        nativeLibraries = [
          "lib/libz3${sharedLibrary}"
          "lib/libz3java${sharedLibrary}"
        ];
        deps = {
          jdk = jdk21;
        };
      };

      meta = removeAttrs previousAttrs.meta [ "mainProgram" ] // {
        description = "Z3 theorem prover library and matching Java JNI bindings";
        platforms = [
          "x86_64-linux"
          "aarch64-linux"
          "aarch64-darwin"
        ];
      };
    }
  )
