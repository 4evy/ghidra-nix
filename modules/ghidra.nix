{
  config,
  lib,
  options,
  ghidraPkgs,
  ghidraPackages,
  ...
}:
let
  cfg = config.programs.ghidra;
  # launch.sh expands caller VM arguments as whitespace-separated words
  javaArgument = lib.types.strMatching "[^ \t\r\n]+";
  absolutePath = lib.types.strMatching "/.*";
  environmentType = lib.types.addCheck (lib.types.attrsOf lib.types.str) (
    values: lib.lists.all lib.strings.isValidPosixName (builtins.attrNames values)
  );
  launchOptions = label: {
    javaOptions = lib.options.mkOption {
      type = lib.types.listOf javaArgument;
      default = [ ];
      example = [ "-XX:ActiveProcessorCount=4" ];
      description = "Extra ${label} JVM args, one word each.";
    };
    maxMemory = lib.options.mkOption {
      type = lib.types.nullOr (lib.types.strMatching "[1-9][0-9]*[kKmMgG]?");
      default = null;
      example = "4G";
      description = "Max ${label} heap size. Null keeps Ghidra's default.";
    };
  };
  configure = ghidraPkgs.callPackage ./ghidra/package.nix {
    inherit lib cfg;
    packages = ghidraPackages;
  };
in
{
  options.programs.ghidra = {
    package = lib.options.mkOption { apply = configure; };
    basePackage = lib.options.mkOption {
      type = lib.types.package;
      internal = true;
      description = "Selected Ghidra package before launcher and extension configuration.";
    };
    extensions = lib.options.mkOption {
      type = lib.types.listOf lib.types.package;
      default = [ ];
      description = "Extra extensions, in addition to the enabled extension catalog.";
    };
    javaOptions = lib.options.mkOption {
      type = lib.types.listOf javaArgument;
      default = [ ];
      example = [ "-Dcpu.core.limit=8" ];
      description = ''
        Shared GUI, headless and BSim JVM args, one word each.
        The PyGhidra launcher also accepts shared -D and -X arguments.
      '';
    };
    gui = launchOptions "GUI";
    headless = launchOptions "headless analyzer";
    bsim = launchOptions "BSim";
    configHome = lib.options.mkOption {
      type = lib.types.nullOr absolutePath;
      default = null;
      description = "Ghidra-only XDG_CONFIG_HOME. Null inherits the runtime default.";
    };
    cacheHome = lib.options.mkOption {
      type = lib.types.nullOr absolutePath;
      default = null;
      description = "Ghidra-only XDG_CACHE_HOME. Null inherits the runtime default.";
    };
    swiftDemangler = lib.options.mkOption {
      type = lib.types.nullOr lib.types.package;
      default = null;
      description = "swift-demangle package, with meta.mainProgram set to its executable.";
    };
    pyghidra.enable = lib.options.mkEnableOption "ghidra-python and PyGhidra desktop launching";
    environment = lib.options.mkOption {
      type = environmentType;
      default = { };
      example = {
        _JAVA_AWT_WM_NONREPARENTING = "1";
      };
      description = ''
        Ghidra-only env vars, overriding inherited values and all defaults.
        No secrets, these go in the Nix store.
      '';
    };
    environmentDefaults = lib.options.mkOption {
      type = environmentType;
      default = { };
      description = ''
        Extra Ghidra env defaults, overriding the typed options.
        Inherited values and environment win. No secrets.
      '';
    };
    extraPackages = lib.options.mkOption {
      type = lib.types.listOf lib.types.package;
      default = [ ];
      description = "Extra tools on Ghidra's private PATH.";
    };
  };

  config.programs.ghidra = {
    # Extend the native NixOS option without adding a competing option default
    package = lib.modules.mkDefault ghidraPackages.ghidra;
    # The AI extension catalog needs the definitions before package.apply
    basePackage = lib.modules.mkAliasDefinitions options.programs.ghidra.package;
  };
}
