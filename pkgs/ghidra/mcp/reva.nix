{
  lib,
  python3Packages,
  jdk25,
  ghidra,
  pyghidra,
  reva,
  moduleRoot ? (ghidra.withExtensions (_: [ reva ])).moduleRoot,
}:
python3Packages.buildPythonApplication (finalAttrs: {
  pname = "ghidra-reva-mcp";
  inherit (reva) version src;
  pyproject = true;
  build-system = [
    python3Packages.setuptools
    python3Packages.setuptools-scm
    python3Packages.wheel
  ];
  env.SETUPTOOLS_SCM_PRETEND_VERSION = finalAttrs.version;
  dependencies = [
    pyghidra
    python3Packages.mcp
    python3Packages.httpx2
  ];
  # Structured Python wrapper arguments are individual shell tokens
  makeWrapperArgs = [
    "--set"
    "GHIDRA_INSTALL_DIR"
    ghidra.installDirectory
    "--set"
    "NIX_GHIDRAHOME"
    moduleRoot
    "--set"
    "JAVA_HOME_OVERRIDE"
    jdk25.home
    "--set"
    "JAVA_HOME"
    jdk25.home
  ];
  doCheck = false;
  doInstallCheck = false;
  dontUsePythonImportsCheck = true;
  passthru = {
    inherit
      ghidra
      reva
      pyghidra
      moduleRoot
      ;
    inherit (reva) updateScript;
  };
  meta = {
    description = "Reva authenticated, session-scoped headless Ghidra stdio MCP server";
    homepage = "https://github.com/cyberkaida/reverse-engineering-assistant";
    license = lib.licenses.asl20;
    mainProgram = "mcp-reva";
    inherit (ghidra.meta) platforms;
  };
})
