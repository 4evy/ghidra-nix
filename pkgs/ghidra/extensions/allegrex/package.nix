{
  lib,
  stdenvNoCC,
  buildGhidraExtension,
  fetchFromGitHub,
  fetchurl,
  unzip,
  jdk25,
  kotlin,
  ghidra,
  ghidra-sleigh,
  nix-update-script,
}:
let
  kotlinCompiler = kotlin.override { jre = jdk25; };
  installRelease = import ../upstream/install-release.nix {
    inherit
      lib
      stdenvNoCC
      unzip
      fetchurl
      ghidra
      ;
  };
  buildExtension = buildGhidraExtension {
    inherit stdenvNoCC ghidra;
    jdk = jdk25;
  };
in
installRelease
  {
    version = "21.6";
    ghidraVersion = "12.2";
    archiveDirectory = "ghidra-allegrex";
    url = "https://github.com/kotcrab/ghidra-allegrex/releases/download/v21.6/ghidra_12.2_PUBLIC_20261031_ghidra-allegrex.zip";
    hash = "sha256-km4/zp5k4hPJqrDU8ckd/QhyYJrOVBnJlubQMeWH4To=";
    exclude = [
      "ghidra-allegrex/.kotlin/*"
      "ghidra-allegrex/gradle/*"
    ];
    postInstall = ''
      install -Dm644 "$extensionRoot/LICENSE" "$out/share/licenses/ghidra-allegrex/LICENSE"
    '';
  }
  (
    buildExtension (finalAttrs: {
      pname = "ghidra-allegrex";
      version = "21.6";
      extensionName = "ghidra-allegrex";
      extensionFiles = [
        "Module.manifest"
        "data"
        "ghidra_scripts"
      ];
      extraJars = [ "${kotlinCompiler}/lib/kotlin-stdlib.jar" ];

      src = fetchFromGitHub {
        owner = "kotcrab";
        repo = "ghidra-allegrex";
        tag = "v${finalAttrs.version}";
        hash = "sha256-H7D94YfG1ht1KckutMVxthzIuahYVdwN0/yCWGPDFxs=";
      };

      nativeBuildInputs = [
        kotlinCompiler
        ghidra-sleigh
      ];

      # Release 21.6 targets Ghidra 12.2 and JVM 25. Compile directly with the
      # packaged Kotlin compiler instead of resolving upstream's Gradle plugins
      buildPhase = ''
        runHook preBuild
        export JAVA_HOME=${jdk25.home}
        classpath="${kotlinCompiler}/lib/kotlin-stdlib.jar:${kotlinCompiler}/lib/annotations-13.0.jar:$classpath"

        find src/main/kotlin -name '*.kt' -print | LC_ALL=C sort > build/kotlin-sources
        find src/main/java -name '*.java' -print | LC_ALL=C sort > build/java-sources
        mapfile -t kotlinSources < build/kotlin-sources
        mapfile -t javaSources < build/java-sources

        # Kotlin resolves the Java sources without emitting their classes. The
        # following javac pass completes the mutually dependent source sets
        kotlinc -jvm-target 25 -jdk-home "$JAVA_HOME" -no-stdlib -no-reflect \
          -classpath "$classpath" -d build/classes \
          "''${kotlinSources[@]}" "''${javaSources[@]}"
        javac -encoding UTF-8 --release 25 \
          -classpath "build/classes:$classpath" -d build/classes @build/java-sources
        cp -r src/main/resources/. build/classes/
        jar --create --file ${lib.strings.escapeShellArg "build/${finalAttrs.jarName}"} \
          --date=1980-01-01T00:00:02Z -C build/classes .

        sleigh -a data/languages
        substituteInPlace extension.properties \
          --replace-fail '@extname@' 'ghidra-allegrex' \
          --replace-fail '@extversion@' '${ghidra.version}'
        runHook postBuild
      '';

      postInstall = ''
        install -Dm644 LICENSE "$out/share/licenses/ghidra-allegrex/LICENSE"
      '';
      passthru = {
        inherit ghidra kotlinCompiler;
        moduleRoot = "${finalAttrs.finalPackage}/lib/ghidra/Ghidra";
        updateScript = nix-update-script {
          attrPath = "ghidra-allegrex";
          extraArgs = [ "--flake" ];
        };
      };
      meta = {
        description = "Allegrex processor, PSP ELF loader, and VFPU support for Ghidra";
        homepage = "https://github.com/kotcrab/ghidra-allegrex";
        changelog = "https://github.com/kotcrab/ghidra-allegrex/blob/v${finalAttrs.version}/CHANGES.md";
        license = lib.licenses.asl20;
      };
    })
  )
