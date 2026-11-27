{
  config,
  lib,
  options,
  ghidraPkgs,
  ...
}:
let
  pkgs = ghidraPkgs;
  cfg = config.programs.ghidra.ai;
  packages = import ../../default.nix { inherit pkgs; };
  # Read the selected input before package.apply adds this extension catalog
  packageOption = options.programs.ghidra.package;
  selectedPackage =
    (lib.modules.mergeDefinitions [
      "programs"
      "ghidra"
      "package"
    ] packageOption.type packageOption.definitionsWithLocations).mergedValue;
  # Build against the full client, not an extension-only wrapper output
  unwrap = package: if package ? ghidra then unwrap package.ghidra else package;
  ghidra = unwrap selectedPackage;
  catalog = import ../../pkgs/ghidra/extensions/catalog.nix {
    inherit pkgs;
    packages = packages // {
      inherit ghidra;
      ghidra-allegrex = packages.ghidra-allegrex.override {
        inherit ghidra;
        jdk25 = ghidra.jdk;
        ghidra-sleigh = ghidra.native.sleigh;
      };
      ghidra-gamecube-loader = packages.ghidra-gamecube-loader.override {
        inherit ghidra;
        jdk25 = ghidra.jdk;
        ghidra-sleigh = ghidra.native.sleigh;
      };
      ghidra-nativeaot = packages.ghidra-nativeaot.override { inherit ghidra; };
      ghidra-mcp-extension = packages.ghidra-mcp-extension.override {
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
      selectedExtensions = lib.lists.unique (
        builtins.filter (extension: extension != null) (builtins.attrValues cfg.extensionPackages)
      );
    };
    programs.ghidra.extensions = lib.modules.mkIf config.programs.ghidra.enable cfg.selectedExtensions;
  };
}
