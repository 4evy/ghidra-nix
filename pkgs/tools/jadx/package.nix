{
  lib,
  stdenvNoCC,
  fetchurl,
  nix-update-script,
  makeWrapper,
  jdk25,
}:
stdenvNoCC.mkDerivation (finalAttrs: {
  pname = "jadx-headless-mcp";
  version = "0.8.0";

  src = fetchurl {
    url = "https://github.com/1013503897/jadx-headless-mcp/releases/download/v${finalAttrs.version}/jadx-headless-mcp-${finalAttrs.version}-all.jar";
    hash = "sha256-S5oBwjhFwSPCF4QBgtK18sJqfKIN7D0IgQsxD8gKI3I=";
  };

  dontUnpack = true;
  nativeBuildInputs = [ makeWrapper ];

  installPhase = ''
    runHook preInstall

    mkdir -p "$out/share/java"
    ln -s "$src" "$out/share/java/jadx-headless-mcp.jar"
    makeWrapper ${lib.meta.getExe' jdk25 "java"} "$out/bin/jadx-headless-mcp" \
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
    updateScript = nix-update-script {
      attrPath = "jadx-headless-mcp";
      extraArgs = [
        "--flake"
        "--override-filename"
        "pkgs/tools/jadx/package.nix"
      ];
    };
  };

  meta = {
    description = "Headless JADX Android decompiler with stdio and HTTP MCP transports";
    homepage = "https://github.com/1013503897/jadx-headless-mcp";
    changelog = "https://github.com/1013503897/jadx-headless-mcp/releases/tag/v${finalAttrs.version}";
    license = lib.licenses.asl20;
    sourceProvenance = [ lib.sourceTypes.binaryBytecode ];
    mainProgram = "jadx-headless-mcp";
    platforms = [
      "x86_64-linux"
      "aarch64-linux"
      "aarch64-darwin"
    ];
  };
})
