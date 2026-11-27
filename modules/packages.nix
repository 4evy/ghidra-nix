# NixOS's native module already installs the client and integrates GDB
{
  packageOption,
  includeClient ? true,
}:
{ config, lib, ... }:
let
  ghidra = config.programs.ghidra;
  rea = config.programs.rea;
  bridge = ghidra.mcp.bridge;
in
{
  config = lib.attrsets.setAttrByPath packageOption (
    lib.modules.mkMerge [
      (lib.modules.mkIf (includeClient && ghidra.enable) [ ghidra.package ])
      (lib.modules.mkIf rea.enable [ rea.finalPackage ])
      (lib.modules.mkIf bridge.enable [ bridge.finalPackage ])
      (lib.modules.mkIf ghidra.enable (
        ghidra.ai.clientPackages ++ ghidra.ai.serverPackages ++ ghidra.ai.extraPackages
      ))
    ]
  );
}
