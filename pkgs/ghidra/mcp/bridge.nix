{
  lib,
  python3Packages,
  source,
}:
python3Packages.buildPythonApplication (finalAttrs: {
  pname = "ghidra-mcp-bridge";
  inherit (source) version src;
  pyproject = true;

  patches = [ ./url.patch ];

  build-system = [ python3Packages.hatchling ];
  dependencies = [
    # FastMCP was removed from the MCP 2.x SDK
    python3Packages.mcp_1
    python3Packages.pydantic
  ];

  doCheck = false;
  doInstallCheck = false;
  passthru = {
    inherit source python3Packages;
    inherit (source) updateScript;
  };

  meta = {
    description = "MCP stdio and SSE bridge to the GhidraMCP HTTP server";
    homepage = "https://github.com/bethington/ghidra-mcp";
    changelog = "https://github.com/bethington/ghidra-mcp/releases/tag/v${finalAttrs.version}";
    license = lib.licenses.asl20;
    mainProgram = "bridge-mcp-ghidra";
    platforms = lib.systems.doubles.unix;
  };
})
