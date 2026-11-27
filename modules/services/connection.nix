{ lib }:
cfg: {
  environment =
    lib.attrsets.filterAttrs (_: value: value != null) {
      GHIDRA_MCP_URL = cfg.url;
      GHIDRA_DEBUGGER_URL = cfg.debuggerUrl;
      GHIDRA_MCP_REQUIRE_PROGRAM_SELECTORS = if cfg.requireProgramSelectors then "1" else "0";
    }
    // cfg.environment;
  arguments = [
    (lib.meta.getExe cfg.package)
    "--transport"
    "stdio"
    (if cfg.lazy then "--lazy" else "--no-lazy")
    "--tools-page-size"
    (toString cfg.toolsPageSize)
  ]
  ++ lib.lists.optionals (cfg.defaultGroups != [ ]) [
    "--default-groups"
    (lib.strings.concatStringsSep "," cfg.defaultGroups)
  ]
  ++ cfg.extraArgs;
}
