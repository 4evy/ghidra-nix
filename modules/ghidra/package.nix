{
  lib,
  pkgs,
  cfg,
  packages,
}:
package:
let
  wrap = pkgs.callPackage ../wrapper.nix { inherit lib; };
  javaOptions = args: if args == [ ] then null else lib.strings.concatStringsSep " " args;
  defaults =
    lib.trivial.pipe
      {
        GUI = cfg.gui;
        HEADLESS = cfg.headless;
        BSIM = cfg.bsim;
      }
      [
        (lib.attrsets.concatMapAttrs (
          name: launch: {
            "GHIDRA_${name}_JAVA_OPTIONS" = javaOptions launch.javaOptions;
            "GHIDRA_${name}_MAXMEM" = launch.maxMemory;
          }
        ))
        (
          launch:
          launch
          // {
            GHIDRA_JAVA_OPTIONS = javaOptions cfg.javaOptions;
            XDG_CONFIG_HOME = cfg.configHome;
            XDG_CACHE_HOME = cfg.cacheHome;
            GHIDRA_SWIFT_DEMANGLER = lib.mapNullable lib.meta.getExe cfg.swiftDemangler;
          }
        )
        (lib.attrsets.filterAttrs (_: value: value != null))
        (environment: environment // cfg.environmentDefaults)
      ];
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
  # Preserve access to the selected installation from the configured package
  unconfiguredPackage = package;
  # Headless clients need the same runtime even without PyGhidra desktop launching
  inherit pyghidraRuntime;
  selectedExtensions = extensions;
}
