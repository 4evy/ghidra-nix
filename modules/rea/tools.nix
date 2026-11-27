{
  lib,
  pkgs,
  packages,
}:
let
  toolSet = pkgs.callPackage ../../pkgs/rea/tools.nix {
    inherit pkgs;
    jadx = packages.jadx-headless-mcp;
    apktool = packages.apktool-source;
    wabt = packages.rea-wabt;
    sigrok = packages.rea-sigrok;
    kuna = packages.kuna;
    pwntoolsPython = packages.rea-pwntools;
    wakaru = packages.wakaru;
    pwndbg = packages.rea-pwndbg;
  };
in
toolSet
// {
  # Keep option names and defaults tied to the catalog used for selection
  options = {
    enable = lib.options.mkEnableOption "the selected analysis tools" // {
      default = true;
      description = ''
        Wrap REA with the selected tools without rebuilding its JavaScript.
        Disable for packages managing their own tools, not to remove them.
      '';
    };
    packages = lib.options.mkOption {
      type = lib.types.submodule {
        options = lib.attrsets.mapAttrs (
          name: tool:
          lib.options.mkPackageOption tool name {
            default = "package";
            nullable = true;
            extraDescription = ''
              Null omits bundled defaults, not runtime discovery.
              Replacements need the same executables and metadata.
            '';
          }
          // {
            defaultText = lib.options.literalExpression "the compatible ${name} package, or null on unsupported hosts";
          }
        ) toolSet.catalog;
      };
      default = { };
      description = ''
        Bundled analysis tools. Native bindings stay with package.
        This grants no debugging or device permissions.
      '';
    };
  };
}
