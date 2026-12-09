{
  config,
  lib,
  ghidraPkgs,
  ghidraPackages,
  ...
}:
let
  pkgs = ghidraPkgs;
  cfg = config.programs.rea;
  toolSet = pkgs.callPackage ./rea/tools.nix {
    inherit lib;
    packages = ghidraPackages;
  };
  selectedTools = toolSet.select cfg.tools.packages;
  settingsEnvironment = lib.trivial.pipe cfg.settings [
    (lib.attrsets.filterAttrs (_: value: value != null))
    (lib.attrsets.mapAttrs (
      name: value:
      if name == "REA_GHIDRA_DISABLED_ANALYZERS" then
        lib.strings.concatStringsSep "," value
      else if builtins.isList value || builtins.isBool value then
        builtins.toJSON value
      else
        toString value
    ))
  ];
  # Keep tool selection in a cheap outer wrapper, not the JavaScript build
  configuredPackage =
    if cfg.tools.enable then
      cfg.package.override {
        runtimeInputs = [ ];
        toolEnvironment = { };
      }
    else
      cfg.package;
  wrap = pkgs.callPackage ./wrapper.nix { inherit lib; };
in
{
  options.programs.rea = {
    enable = lib.options.mkEnableOption "the REA CLI and MCP server";
    package = lib.options.mkPackageOption ghidraPackages "rea" {
      pkgsText = "ghidra-nix.packages.\${pkgs.system}";
      extraDescription = "With tools.enable, it must accept runtimeInputs and toolEnvironment overrides.";
    };
    finalPackage = lib.options.mkOption {
      type = lib.types.package;
      readOnly = true;
      description = "REA with the selected settings, tools and env vars.";
    };
    environment = lib.options.mkOption {
      type = lib.types.addCheck (lib.types.attrsOf lib.types.str) (
        environment: lib.lists.all lib.strings.isValidPosixName (builtins.attrNames environment)
      );
      default = { };
      example = {
        REA_LOG_LEVEL = "debug";
      };
      description = ''
        REA-only env vars, overriding inherited values, settings and package
        defaults. No secrets, these go in the Nix store.
      '';
    };
    settings = lib.options.mkOption {
      type = lib.types.submodule {
        options = import ./rea/settings.nix { inherit lib; };
      };
      default = { };
      description = ''
        Launcher env defaults. Inherited values win, null leaves them alone.
        This doesn't manage REA's mutable config or runtime files.
      '';
    };
    extraPackages = lib.options.mkOption {
      type = lib.types.listOf lib.types.package;
      default = [ ];
      description = ''
        Extra tools on REA's private PATH. Explicit tool command env vars win.
      '';
    };
    tools = toolSet.options;
  };

  config.programs.rea.finalPackage = wrap {
    name = "rea-configured";
    package = configuredPackage;
    inherit (cfg) environment;
    extraPackages = lib.lists.optionals cfg.tools.enable selectedTools.packages ++ cfg.extraPackages;
    environmentDefaults =
      lib.attrsets.optionalAttrs cfg.tools.enable selectedTools.environment // settingsEnvironment;
  };
}
