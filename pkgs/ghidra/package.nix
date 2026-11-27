{
  lib,
  stdenv,
  callPackage,
  gradle_9,
  jdk25,
  protobuf,
  extensionCatalog,
  ghidraBase,
  withDarwinSigning,
  ghidraSource,
  ghidraNative,
  ghidraBsimPostgresql,
  ghidraZ3,
  ghidraJna,
  ghidraFlatlaf,
  ghidraJython,
  pythonWheels,
  pythonPackages,
}:
let
  releaseName = "NIX";
  distroPrefix = "ghidra_${ghidraSource.version}_${releaseName}";
  platform =
    {
      x86_64-linux = "linux_x86_64";
      aarch64-linux = "linux_arm_64";
      aarch64-darwin = "mac_arm_64";
    }
    .${stdenv.hostPlatform.system};
  gradleJdk = gradle_9.override { java = jdk25; };
  launchers = callPackage ./build/launchers.nix { inherit jdk25 pythonPackages; };
  knowledge = callPackage ./knowledge/install.nix { };
in
(withDarwinSigning (
  ghidraBase.override {
    inherit stdenv;
    gradle_9 = gradleJdk;
    openjdk25 = jdk25;
    protobuf_21 = protobuf;
  }
)).overrideAttrs
  (
    finalAttrs: previousAttrs:
    let
      dependencies = callPackage ./build/dependencies.nix {
        inherit
          ghidraZ3
          ghidraJna
          ghidraFlatlaf
          ghidraJython
          pythonWheels
          platform
          ;
        inherit (finalAttrs) mitmCache;
      };
      patching = callPackage ./build/patches.nix {
        inherit jdk25 protobuf releaseName;
        previousPatches = previousAttrs.patches;
        dependencyPatch = dependencies.postPatch;
      };
      gradle = callPackage ./build/gradle.nix {
        inherit jdk25 gradleJdk stdenv;
        pkg = finalAttrs.finalPackage;
        dependencyLock = dependencies.lock;
      };
      helpers = callPackage ./extensions/build.nix { ghidra = finalAttrs.finalPackage; };
    in
    {
      inherit (ghidraSource) version src;
      outputs = [
        "out"
        "doc"
        "sdk"
        "server"
        "extensions"
      ];
      inherit (patching) patches postPatch;
      strictDeps = true;
      dontStrip = false;
      doCheck = false;
      doInstallCheck = false;
      enableParallelBuilding = !stdenv.hostPlatform.isDarwin;
      # Maven JARs contain non-ASCII class names that Gradle enumerates for proto
      env =
        previousAttrs.env
        // lib.attrsets.optionalAttrs stdenv.hostPlatform.isLinux {
          LC_ALL = "C.UTF-8";
        };
      inherit (gradle) mitmCache gradleFlags gradleBuildTask;
      preBuild = dependencies.preBuild;
      installPhase = callPackage ./build/install.nix {
        inherit
          ghidraNative
          ghidraBsimPostgresql
          platform
          distroPrefix
          ;
        installDependencies = dependencies.install;
      };
      postFixup =
        launchers.postFixup
        + knowledge.postFixup
        + ''
          ln -s "$out/lib/ghidra/Ghidra/Features/PlatformKnowledge" "$sdk/lib/ghidra/Ghidra/Features/"
        '';
      passthru = {
        inherit
          releaseName
          distroPrefix
          platform
          ghidraSource
          ghidraBase
          pythonPackages
          ;
        inherit (ghidraSource) updateScript;
        native = ghidraNative;
        bsimPostgresql = ghidraBsimPostgresql.postgresql.withPackages (_: [ ghidraBsimPostgresql ]);
        jdk = jdk25;
        gradle = gradleJdk;
        extensionSet = extensionCatalog;
        dependencyLock = dependencies.lock;
        platformHeaders = knowledge.headers;
        installDirectory = "${finalAttrs.finalPackage}/lib/ghidra";
        moduleRoot = "${finalAttrs.finalPackage}/lib/ghidra/Ghidra";
        serverDirectory = "${finalAttrs.finalPackage.server}/lib/ghidra";
        extensionArchive =
          name:
          "${finalAttrs.finalPackage.extensions}/lib/ghidra/Extensions/Ghidra/${distroPrefix}_${name}.zip";
        refreshDependencies = finalAttrs.mitmCache.updateScript;
        inherit (launchers) executables;
        inherit (helpers) buildGhidraExtension buildGhidraScripts;
        withExtensions = callPackage ./extensions/with.nix {
          ghidra = finalAttrs.finalPackage;
          extensions = extensionCatalog;
        };
        dependencies = {
          z3 = ghidraZ3;
          jna = ghidraJna;
          flatlaf = ghidraFlatlaf;
          jython = ghidraJython;
          wheels = pythonWheels;
        };
      };
      meta = previousAttrs.meta // {
        description = "Source-built Ghidra software reverse engineering suite";
        changelog = "https://github.com/NationalSecurityAgency/ghidra/blob/Ghidra_${ghidraSource.version}_build/Ghidra/Configurations/Public_Release/src/global/docs/ChangeHistory.md";
        outputsToInstall = [ "out" ];
        sourceProvenance = with lib.sourceTypes; [
          fromSource
          binaryBytecode
          binaryNativeCode
        ];
      };
    }
  )
