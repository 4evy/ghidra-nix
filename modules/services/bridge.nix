{
  config,
  lib,
  ghidraPkgs,
  ...
}:
let
  pkgs = ghidraPkgs;
  cfg = config.programs.ghidra.mcp.bridge;
  packages = import ../../default.nix { inherit pkgs; };
  runtimePath = lib.types.addCheck lib.types.str (
    path: lib.strings.hasPrefix "/" path && !lib.strings.hasPrefix builtins.storeDir path
  );
  connection = import ./connection.nix { inherit lib; } cfg;
  service = config.services.ghidra-mcp;
  serviceIsLocal = builtins.elem service.bindAddress [
    "127.0.0.1"
    "::1"
    "localhost"
    "0.0.0.0"
    "::"
  ];
  serviceHost =
    let
      address =
        if service.bindAddress == "::" then
          "::1"
        else if service.bindAddress == "0.0.0.0" then
          "127.0.0.1"
        else
          service.bindAddress;
    in
    if lib.strings.hasInfix ":" address then "[${address}]" else address;
in
{
  options.programs.ghidra.mcp.bridge = {
    enable = lib.options.mkEnableOption "the GhidraMCP bridge wrapper";
    package = lib.options.mkPackageOption packages "ghidra-mcp-bridge" {
      pkgsText = "ghidra-nix.packages.\${pkgs.system}";
      extraDescription = "The wrapper adds your connection settings.";
    };
    finalPackage = lib.options.mkOption {
      type = lib.types.package;
      readOnly = true;
      description = "Bridge wrapper to install or register with an MCP client.";
    };
    url = lib.options.mkOption {
      type = lib.types.nullOr lib.types.str;
      default = null;
      description = ''
        Loopback HTTP endpoint (GHIDRA_MCP_URL). Leave unset for Unix-socket
        discovery and TCP fallback. For system services, set
        http://127.0.0.1:8089 and put the token in environmentFile.
        Tunnel remote endpoints locally.
      '';
    };
    debuggerUrl = lib.options.mkOption {
      type = lib.types.nullOr lib.types.str;
      default = null;
      description = ''
        Loopback dbgeng/WinDbg HTTP proxy (GHIDRA_DEBUGGER_URL), not Ghidra's
        native GDB/LLDB debugger. Unset disables proxy tools. This module
        doesn't install a debugger server.
      '';
    };
    lazy = lib.options.mkOption {
      type = lib.types.bool;
      default = true;
      description = "Lazy tool-group discovery (--lazy/--no-lazy).";
    };
    defaultGroups = lib.options.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [ ];
      description = "Initial lazy tool groups (--default-groups).";
    };
    toolsPageSize = lib.options.mkOption {
      type = lib.types.ints.unsigned;
      default = 0;
      description = "Tools per tools/list page. Zero disables pagination.";
    };
    requireProgramSelectors = lib.options.mkOption {
      type = lib.types.bool;
      default = true;
      description = "Require program selectors to prevent cross-program routing.";
    };
    environment = lib.options.mkOption {
      type = lib.types.addCheck (lib.types.attrsOf lib.types.str) (
        value: builtins.all lib.strings.isValidPosixName (builtins.attrNames value)
      );
      default = { };
      description = "Non-secret bridge environment. Values enter the Nix store.";
    };
    environmentFile = lib.options.mkOption {
      type = lib.types.nullOr runtimePath;
      default = null;
      description = ''
        Runtime POSIX shell file sourced after environment, with automatic
        export. Put GHIDRA_MCP_AUTH_TOKEN here. It runs as the bridge user,
        so don't let untrusted users write it. Nix never stores its contents.
      '';
    };
    extraArgs = lib.options.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [ ];
      description = "Extra bridge arguments, without secrets.";
    };
  };
  # Upstream refuses non-loopback backend URLs, so require a local tunnel
  # when the service binds only an external interface
  config.assertions = [
    {
      assertion =
        !cfg.enable
        || !service.enable
        || serviceIsLocal
        || cfg.url != null
        || cfg.environment ? GHIDRA_MCP_URL;
      message = "The GhidraMCP bridge needs a loopback URL or tunnel in programs.ghidra.mcp.bridge.url when services.ghidra-mcp binds only a non-loopback interface";
    }
  ];
  config.programs.ghidra.mcp.bridge.url = lib.modules.mkIf (service.enable && serviceIsLocal) (
    lib.modules.mkDefault "http://${serviceHost}:${toString service.port}"
  );
  config.programs.ghidra.mcp.bridge.environmentFile = lib.modules.mkIf service.enable (
    lib.modules.mkDefault service.environmentFile
  );
  config.programs.ghidra.mcp.bridge.finalPackage = pkgs.writeShellScriptBin "bridge-mcp-ghidra" ''
    set -eu
    ${lib.strings.concatMapAttrsStringSep "\n" (
      name: value: "export ${lib.strings.escapeShellArg "${name}=${value}"}"
    ) connection.environment}
    ${lib.strings.optionalString (cfg.environmentFile != null) ''
      set -a
      . ${lib.strings.escapeShellArg cfg.environmentFile}
      set +a
    ''}
    exec ${lib.strings.escapeShellArgs connection.arguments} "$@"
  '';
}
