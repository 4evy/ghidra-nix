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
  bridge = config.programs.ghidra.mcp.bridge;
  bridgeConnection = import ../services/connection.nix { inherit lib; } bridge;
  environmentType = lib.types.addCheck (lib.types.attrsOf lib.types.str) (
    values: builtins.all lib.strings.isValidPosixName (builtins.attrNames values)
  );
  runtimePath = lib.types.strMatching "/.*";
  serverType = lib.types.submodule {
    options = {
      enable = lib.options.mkOption {
        type = lib.types.bool;
        default = true;
        description = "Include this server when clients select the full registry.";
      };
      command = lib.options.mkOption {
        type = lib.types.nonEmptyStr;
        description = "Stdio MCP executable. Use a store path to avoid PATH ambiguity.";
      };
      args = lib.options.mkOption {
        type = lib.types.listOf lib.types.str;
        default = [ ];
        description = "MCP arguments. Public in the Nix store.";
      };
      environment = lib.options.mkOption {
        type = environmentType;
        default = { };
        description = "Non-secret MCP environment. Public in the Nix store.";
      };
      environmentFile = lib.options.mkOption {
        type = lib.types.nullOr (
          lib.types.addCheck runtimePath (path: !lib.strings.hasPrefix builtins.storeDir path)
        );
        default = null;
        description = ''
          Trusted runtime POSIX shell file, sourced after environment with
          automatic export. Nix never reads it. Put credentials here, not in
          environment or args, and restrict its permissions.
        '';
      };
    };
  };
  selected = lib.attrsets.filterAttrs (_: server: server.enable) cfg.servers;
  wrappers = lib.attrsets.mapAttrs (
    name: server:
    pkgs.writeShellScriptBin "ghidra-ai-mcp-${name}" ''
      set -eu
      ${lib.strings.concatMapAttrsStringSep "\n" (
        key: value: "export ${lib.strings.escapeShellArg "${key}=${value}"}"
      ) server.environment}
      ${lib.strings.optionalString (server.environmentFile != null) ''
        set -a
        . ${lib.strings.escapeShellArg server.environmentFile}
        set +a
      ''}
      exec ${lib.strings.escapeShellArgs ([ server.command ] ++ server.args)} "$@"
    ''
  ) selected;
  ghidra = config.programs.ghidra.package.unconfiguredPackage;
  extensions = config.programs.ghidra.package.selectedExtensions;
  extensionRoot = ghidra.withExtensions (_: extensions);
  # Headless services also work when the client MCP extension is opted out
  headlessExtension =
    if cfg.extensionPackages.ghidra-mcp != null then
      cfg.extensionPackages.ghidra-mcp
    else
      let
        base = extensionRoot.ghidra;
      in
      packages.ghidra-mcp-extension.override {
        ghidra = base;
        jdk25 = base.jdk;
      };
  headlessRoot = ghidra.withExtensions (_: lib.lists.unique (extensions ++ [ headlessExtension ]));
  headless = packages.ghidra-mcp-headless.override {
    inherit ghidra;
    jdk25 = ghidra.jdk;
    extension = headlessRoot;
  };
  backendConfig = pkgs.writeText "ghidra-ai-backend.json" (
    builtins.toJSON {
      backend = [ (lib.meta.getExe headless) ] ++ cfg.backend.args;
      bridge = bridgeConnection.arguments;
      inherit (cfg.backend)
        maxMemory
        allowScripts
        fileRoot
        startupTimeout
        ;
    }
  );
  ownedBackend = pkgs.writeShellScriptBin "ghidra-ai-backend" ''
    exec ${pkgs.python315.interpreter} ${./backend.py} ${backendConfig} "$@"
  '';
  reva = pkgs.callPackage ../../pkgs/ghidra/mcp/reva.nix {
    inherit ghidra;
    jdk25 = ghidra.jdk;
    inherit (ghidra.pythonPackages) pyghidra;
    reva = cfg.extensionPackages.reva;
    moduleRoot = extensionRoot.moduleRoot;
  };
  nativeaotAdapter = packages.rea-ghidra-nativeaot.override {
    inherit ghidra;
    ghidraNativeaot = cfg.extensionPackages.nativeaot;
    rea = config.programs.rea.package;
  };
  nativeaot = pkgs.writeShellScriptBin "rea-nativeaot-mcp" ''
    export REA_GHIDRA_NATIVEAOT_JAR=${nativeaotAdapter.jar}
    exec ${lib.meta.getExe config.programs.rea.finalPackage} mcp "$@"
  '';
in
{
  options.programs.ghidra.ai = {
    servers = lib.options.mkOption {
      type = lib.types.addCheck (lib.types.attrsOf serverType) (
        values:
        builtins.all (name: builtins.match "[a-zA-Z0-9_-]+" name != null) (builtins.attrNames values)
      );
      default = { };
      description = ''
        Stdio MCP servers. Connected Ghidra includes the built-ins by default.
        Disable entries, override command/environment or add named servers.
        REA also connects its own packaged engines and runtime adapters.
      '';
    };
    enabledServers = lib.options.mkOption {
      type = lib.types.attrsOf serverType;
      readOnly = true;
      description = "Enabled servers wrapped with their environment and runtime secrets.";
    };
    serverPackages = lib.options.mkOption {
      type = lib.types.listOf lib.types.package;
      readOnly = true;
      description = "Standalone configured MCP launchers.";
    };
    backend = {
      mode = lib.options.mkOption {
        type = lib.types.enum [
          "spawn"
          "external"
        ];
        default =
          if config.services.ghidra-mcp.enable || config.programs.ghidra.mcp.bridge.url != null then
            "external"
          else
            "spawn";
        description = ''
          Spawn owns an authenticated headless backend per MCP connection,
          using an ephemeral loopback port and separate state. External uses
          the configured bridge to a GUI or service. Open an existing project
          and save edits before closing the client to keep them.
        '';
      };
      startupTimeout = lib.options.mkOption {
        type = lib.types.ints.positive;
        default = 180;
        description = "Seconds to wait for the spawned backend.";
      };
      maxMemory = lib.options.mkOption {
        type = lib.types.strMatching "[1-9][0-9]*[kKmMgG]?";
        default = "4G";
        description = "Spawned backend Java heap limit.";
      };
      allowScripts = lib.options.mkEnableOption "arbitrary Java scripts in the spawned GhidraMCP backend";
      fileRoot = lib.options.mkOption {
        type = lib.types.nullOr runtimePath;
        default = null;
        description = "Spawned backend file root. Null restricts access to the client's launch directory.";
      };
      args = lib.options.mkOption {
        type = lib.types.listOf lib.types.str;
        default = [ ];
        example = [
          "--project"
          "/home/user/projects/firmware"
        ];
        description = ''
          Backend startup arguments, e.g. a project or binary.
          Loopback binding and an ephemeral port are enforced.
        '';
      };
    };
  };

  config = lib.modules.mkMerge [
    {
      services.ghidra-mcp.package = lib.modules.mkDefault headless;
      programs.ghidra.ai.enabledServers = lib.attrsets.mapAttrs (name: _: {
        command = lib.meta.getExe wrappers.${name};
      }) selected;
      programs.ghidra.ai.serverPackages = builtins.attrValues wrappers;
    }
    (lib.modules.mkIf config.programs.ghidra.enable {
      programs.ghidra.ai.servers = {
        rea = {
          enable = lib.modules.mkDefault false;
          command = lib.modules.mkDefault (lib.meta.getExe config.programs.rea.finalPackage);
          args = lib.modules.mkDefault [ "mcp" ];
        };
        reva = {
          enable = lib.modules.mkDefault (cfg.extensionPackages.reva != null);
          command = lib.modules.mkDefault (lib.meta.getExe reva);
        };
        ghidra = {
          enable = lib.modules.mkDefault (cfg.extensionPackages.ghidra-mcp != null);
          command = lib.modules.mkDefault (
            lib.meta.getExe (
              if cfg.backend.mode == "spawn" then ownedBackend else config.programs.ghidra.mcp.bridge.finalPackage
            )
          );
          environment = lib.modules.mkDefault (
            if cfg.backend.mode == "spawn" then bridgeConnection.environment else { }
          );
          environmentFile = lib.modules.mkDefault (
            if cfg.backend.mode == "spawn" then bridge.environmentFile else null
          );
        };
        jadx = {
          enable = lib.modules.mkDefault false;
          command = lib.modules.mkDefault (lib.meta.getExe packages.jadx-headless-mcp);
        };
        rea-nativeaot = {
          enable = lib.modules.mkDefault false;
          command = lib.modules.mkDefault (lib.meta.getExe nativeaot);
        };
      };
    })
  ];
}
