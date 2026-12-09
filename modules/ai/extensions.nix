{
  config,
  lib,
  ghidraPkgs,
  ghidraPackages,
  ...
}:
let
  cfg = config.programs.ghidra.ai;
  unwrap = package: if package ? ghidra then unwrap package.ghidra else package;
  ghidra = unwrap config.programs.ghidra.basePackage;
  catalog = import ../../pkgs/ghidra/extensions/catalog.nix {
    pkgs = ghidraPkgs;
    packages = ghidraPackages // {
      inherit ghidra;
      ghidra-allegrex = ghidraPackages.ghidra-allegrex.override {
        inherit ghidra;
        jdk25 = ghidra.jdk;
        ghidra-sleigh = ghidra.native.sleigh;
      };
      ghidra-gamecube-loader = ghidraPackages.ghidra-gamecube-loader.override {
        inherit ghidra;
        jdk25 = ghidra.jdk;
        ghidra-sleigh = ghidra.native.sleigh;
      };
      ghidra-nativeaot = ghidraPackages.ghidra-nativeaot.override { inherit ghidra; };
      ghidra-mcp-extension = ghidraPackages.ghidra-mcp-extension.override {
        inherit ghidra;
        jdk25 = ghidra.jdk;
      };
      ghidra-z3 = ghidra.dependencies.z3;
    };
  };
in
{
  options.programs.ghidra.ai = {
    extensionPackages = lib.options.mkOption {
      type = lib.types.attrsOf (lib.types.nullOr lib.types.package);
      default = { };
      description = ''
        Ghidra 12.2 extensions, defaulting to the catalog packages. Set entries
        to null, replace packages or add custom names. Packages must target the
        selected Ghidra API and provide lib/ghidra/Ghidra/Extensions.
        Arbitrary extensions aren't guaranteed compatible.
      '';
    };
    selectedExtensions = lib.options.mkOption {
      type = lib.types.listOf lib.types.package;
      readOnly = true;
      description = ''
        Non-null extensions, sorted by key and deduplicated.
        Installed automatically when Ghidra is enabled.
      '';
    };
  };

  config = {
    programs.ghidra.ai = {
      extensionPackages = lib.attrsets.mapAttrs (_: lib.modules.mkDefault) catalog;
      selectedExtensions = lib.trivial.pipe cfg.extensionPackages [
        builtins.attrValues
        (builtins.filter (extension: extension != null))
        lib.lists.unique
      ];
    };
    programs.ghidra.extensions = lib.modules.mkIf config.programs.ghidra.enable cfg.selectedExtensions;
  };
}
