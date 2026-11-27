{
  config,
  lib,
  ghidraPkgs,
  ...
}:
let
  pkgs = ghidraPkgs;
  cfg = config.programs.ghidra.ai;
  packages = import ../../default.nix { inherit pkgs; };
in
{
  imports = [
    ./extensions.nix
    ./servers.nix
    ./clients.nix
  ];

  options.programs.ghidra.ai = {
    installation = lib.options.mkOption {
      type = lib.types.package;
      readOnly = true;
      description = "Ghidra with selected extensions laid out for REA discovery.";
    };
    instructions = lib.options.mkOption {
      type = lib.types.lines;
      default = builtins.readFile ./instructions.md;
      description = "Extra client guidance. Public in the Nix store, so no credentials.";
    };
    instructionsFile = lib.options.mkOption {
      type = lib.types.path;
      readOnly = true;
      description = "Shared guidance file for the selected clients.";
    };
    extraPackages = lib.options.mkOption {
      type = lib.types.listOf lib.types.package;
      default = [ ];
      description = "Extra packages installed with the AI profile.";
    };
  };

  config = lib.modules.mkMerge [
    {
      programs.ghidra.ai.installation = packages.rea-ghidra.override {
        ghidra = config.programs.ghidra.package.unconfiguredPackage;
        extensions = config.programs.ghidra.package.selectedExtensions;
      };
      programs.ghidra.ai.instructionsFile = pkgs.writeText "ghidra-ai-instructions.md" cfg.instructions;
    }
    (lib.modules.mkIf config.programs.ghidra.enable {
      programs.ghidra.pyghidra.enable = lib.modules.mkDefault true;
      programs.rea.enable = lib.modules.mkDefault cfg.servers.rea.enable;
      # Bind REA's release policy and runtime to the same selected installation
      programs.rea.package = lib.modules.mkDefault (packages.rea.override { ghidra = cfg.installation; });
      programs.ghidra.mcp.bridge.enable = lib.modules.mkDefault cfg.servers.ghidra.enable;
    })
  ];
}
