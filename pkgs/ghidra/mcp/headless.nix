{
  lib,
  writeShellScriptBin,
  jdk25,
  ghidra,
  extension,
}:
(writeShellScriptBin "ghidra-mcp-headless" ''
  export JAVA_HOME_OVERRIDE=${jdk25.home}
  export NIX_GHIDRAHOME=${extension.moduleRoot}
  exec ${ghidra.installDirectory}/support/launch.sh fg jdk GhidraMCP \
    "''${GHIDRA_MCP_MAXMEM:-4G}" "-Djava.awt.headless=true" \
    com.xebyte.headless.GhidraMCPHeadlessServer "$@"
'').overrideAttrs
  (old: {
    passthru = (old.passthru or { }) // {
      inherit ghidra extension;
      inherit (extension) version src updateScript;
    };
    meta = {
      description = "Headless GhidraMCP HTTP server using source-built Ghidra";
      homepage = "https://github.com/bethington/ghidra-mcp";
      license = lib.licenses.asl20;
      mainProgram = "ghidra-mcp-headless";
      inherit (ghidra.meta) platforms;
    };
  })
