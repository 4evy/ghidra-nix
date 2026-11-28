{
  lib,
  pkgs,
  cfg,
  packages,
}:
let
  wrap = pkgs.callPackage ../wrapper.nix { inherit lib; };
  javaOptions = args: if args == [ ] then null else lib.strings.concatStringsSep " " args;
  defaults =
    lib.attrsets.filterAttrs (_: value: value != null) (
      lib.attrsets.concatMapAttrs
        (name: launch: {
          "GHIDRA_${name}_JAVA_OPTIONS" = javaOptions launch.javaOptions;
          "GHIDRA_${name}_MAXMEM" = launch.maxMemory;
        })
        {
          GUI = cfg.gui;
          HEADLESS = cfg.headless;
          BSIM = cfg.bsim;
        }
      // {
        GHIDRA_JAVA_OPTIONS = javaOptions cfg.javaOptions;
        XDG_CONFIG_HOME = cfg.configHome;
        XDG_CACHE_HOME = cfg.cacheHome;
        GHIDRA_SWIFT_DEMANGLER =
          if cfg.swiftDemangler == null then null else lib.meta.getExe cfg.swiftDemangler;
      }
    )
    // cfg.environmentDefaults;
in
package:
let
  extensions = lib.lists.unique ((package.selectedExtensions or [ ]) ++ cfg.extensions);
  extended = if cfg.extensions == [ ] then package else package.withExtensions (_: extensions);
  # installDirectory remains the full client while moduleRoot adds extensions
  pythonClient = packages.ghidra-pyghidra.override {
    ghidra = extended;
    jdk25 = package.jdk;
    inherit (package.pythonPackages) pyghidra ghidratrace;
  };
  configureClient =
    client:
    if defaults == { } && cfg.environment == { } && cfg.extraPackages == [ ] then
      client
    else
      wrap {
        name = "ghidra-configured-${client.version or "client"}";
        package = client;
        inherit (cfg) environment extraPackages;
        environmentDefaults = defaults;
      };
  pyghidraRuntime = configureClient pythonClient;
in
(if cfg.pyghidra.enable then pyghidraRuntime else configureClient extended)
// {
  # AI backends share the selected installation without nesting this wrapper
  unconfiguredPackage = package;
  # Headless clients need the same runtime even without PyGhidra desktop launching
  inherit pyghidraRuntime;
  selectedExtensions = extensions;
}
