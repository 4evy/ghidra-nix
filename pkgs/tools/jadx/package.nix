{
  lib,
  stdenvNoCC,
  stageSourceTrees,
  fetchFromGitHub,
  callPackage,
  makeWrapper,
  gradle_9,
  jdk17,
  jdk21,
  jdk25,
}:
let
  updateScript = callPackage ./update { };
  # JADX's Error Prone compiler plugin needs Java 21, the facade targets Java 17
  gradle =
    (gradle_9.override {
      java = jdk21;
      javaToolchains = [ jdk17.home ];
    }).overrideAttrs
      (old: {
        passthru = (old.passthru or { }) // {
          inherit updateScript;
        };
      });
  engineRevision = "28ff15e4ae69950aebea110a13e5ab895d234dfc";
  engineSrc =
    (fetchFromGitHub {
      owner = "skylot";
      repo = "jadx";
      rev = engineRevision;
      hash = "sha256-qwGFMj18xJOrBudthAIeKc/PT0uUzjmTgBYovF4A/94=";
    }).overrideAttrs
      (old: {
        passthru = (old.passthru or { }) // {
          inherit updateScript;
        };
      });
in
stdenvNoCC.mkDerivation (finalAttrs: {
  pname = "jadx-headless-mcp";
  version = "0.8.0";

  src =
    (fetchFromGitHub {
      owner = "1013503897";
      repo = "jadx-headless-mcp";
      rev = finalAttrs.passthru.sourceRevision;
      hash = "sha256-3hW8jRcVUNEuKPbviVmc1XjshhEMUrOLW19viCdXg20=";
    }).overrideAttrs
      (old: {
        passthru = (old.passthru or { }) // {
          inherit updateScript;
        };
      });

  # Composite substitution compiles every JADX engine/input dependency from
  # source instead of resolving the corresponding io.github.skylot JARs
  postPatch = ''
    ${stageSourceTrees [
      {
        source = engineSrc;
        destination = "jadx-source";
      }
    ]}
    printf '\nincludeBuild("jadx-source")\n' >> settings.gradle.kts
  '';
  env.JADX_VERSION = "1.5.6";

  nativeBuildInputs = [
    gradle
    makeWrapper
  ];
  # Gradle resolves the fixed dependency cache through a loopback proxy
  __darwinAllowLocalNetworking = true;
  # Maven supplies the compiler, MCP SDK and support libraries as JVM bytecode
  # Both the MCP application and JADX engine are compiled from pinned sources
  mitmCache = gradle.fetchDeps {
    pkg = finalAttrs.finalPackage;
    data = ./deps.json;
  };
  gradleBuildTask = "shadowJar";
  gradleUpdateTask = "shadowJar";
  gradleFlags = [
    "-Pkotlin.compiler.execution.strategy=in-process"
    "--max-workers=2"
  ];

  installPhase = ''
    runHook preInstall

    install -Dm444 build/libs/jadx-headless-mcp-${finalAttrs.version}-all.jar \
      "$out/share/java/jadx-headless-mcp.jar"
    makeWrapper ${lib.meta.getExe jdk25} "$out/bin/jadx-headless-mcp" \
      --add-flags '-Xms128M' \
      --add-flags '-XX:MaxRAMPercentage=60.0' \
      --add-flags '-Dorg.slf4j.simpleLogger.logFile=System.err' \
      --add-flags '-Dorg.slf4j.simpleLogger.defaultLogLevel=warn' \
      --add-flags '-Dorg.slf4j.simpleLogger.showDateTime=false' \
      --add-flags '-Dorg.slf4j.simpleLogger.showThreadName=false' \
      --add-flags '-Dorg.slf4j.simpleLogger.levelInBrackets=true' \
      --add-flags "-jar $out/share/java/jadx-headless-mcp.jar"

    runHook postInstall
  '';

  passthru = {
    jar = "${finalAttrs.finalPackage}/share/java/jadx-headless-mcp.jar";
    inherit gradle;
    engineSource = engineSrc;
    engineVersion = finalAttrs.env.JADX_VERSION;
    dependencyManifest = ./deps.json;
    dependencyRecorder = finalAttrs.mitmCache.updateScript;
    inherit updateScript;
    sourceRevision = "2b2a560e8035169f75e3c4f1695e773f9c0eebd0";
    engineSourceRevision = engineRevision;
  };

  meta = {
    description = "Headless JADX Android decompiler with stdio and HTTP MCP transports";
    homepage = "https://github.com/1013503897/jadx-headless-mcp";
    changelog = "https://github.com/1013503897/jadx-headless-mcp/releases/tag/v${finalAttrs.version}";
    license = lib.licenses.asl20;
    sourceProvenance = [
      lib.sourceTypes.fromSource
      lib.sourceTypes.binaryBytecode
    ];
    mainProgram = "jadx-headless-mcp";
    platforms = [
      "x86_64-linux"
      "aarch64-linux"
      "aarch64-darwin"
    ];
  };
})
