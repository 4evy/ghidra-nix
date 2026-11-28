{
  config,
  lib,
  ghidraPkgs,
  ...
}:
let
  pkgs = ghidraPkgs;
  cfg = config.programs.ghidra.ai;
  names = [
    "opencode"
    "pi"
    "omp"
    "codex"
    "claude"
  ];
  python = pkgs.python315.withPackages (ps: [
    ps.json5
    ps.tomlkit
  ]);
  json = pkgs.formats.json { };
  toml = pkgs.formats.toml { };
  selectedNames =
    name:
    if cfg.clients.${name}.servers == null then
      builtins.attrNames cfg.enabledServers
    else
      cfg.clients.${name}.servers;
  selected =
    name:
    lib.attrsets.filterAttrs (server: _: builtins.elem server (selectedNames name)) cfg.enabledServers;
  stdio =
    name:
    lib.attrsets.mapAttrs (_: server: {
      inherit (server) command args;
      env = server.environment;
    }) (selected name);
  settings = {
    opencode = {
      instructions = [ (toString cfg.instructionsFile) ];
      mcp.servers = lib.attrsets.mapAttrs (_: server: {
        type = "local";
        disabled = false;
        command = [ server.command ] ++ server.args;
        environment = server.environment;
        timeout = {
          startup = cfg.clients.opencode.startupTimeoutSeconds * 1000;
          catalog = cfg.clients.opencode.timeoutSeconds * 1000;
          execution = cfg.clients.opencode.timeoutSeconds * 1000;
        };
      }) (selected "opencode");
    };
    pi.mcpServers = lib.attrsets.mapAttrs (
      _: server:
      server
      // {
        enabled = true;
        exposure = "codemode";
        timeout = cfg.clients.pi.timeoutSeconds;
      }
    ) (stdio "pi");
    omp.mcpServers = lib.attrsets.mapAttrs (
      _: server:
      server
      // {
        type = "stdio";
        enabled = true;
        timeout = cfg.clients.omp.timeoutSeconds * 1000;
      }
    ) (stdio "omp");
    codex.mcp_servers = lib.attrsets.mapAttrs (
      _: server:
      server
      // {
        enabled = true;
        startup_timeout_sec = cfg.clients.codex.startupTimeoutSeconds;
        tool_timeout_sec = cfg.clients.codex.timeoutSeconds;
      }
    ) (stdio "codex");
    claude.mcpServers = lib.attrsets.mapAttrs (
      _: server:
      server
      // {
        type = "stdio";
        timeout = cfg.clients.claude.timeoutSeconds * 1000;
      }
    ) (stdio "claude");
  };
  configs = lib.attrsets.genAttrs names (
    name:
    if name == "codex" then
      toml.generate "ghidra-codex.toml" settings.codex
    else
      json.generate "ghidra-${name}.json" settings.${name}
  );
  piExtension = pkgs.replaceVars ./pi/register.ts {
    configFile = toString configs.pi;
  };
  ompManifest = json.generate "ghidra-omp-plugin.json" {
    name = "ghidra-ai";
    version = "1.0.0";
    description = "Connected Ghidra reverse-engineering MCP servers";
  };
  ompExtension = pkgs.runCommand "ghidra-omp-mcp" { } ''
    mkdir -p "$out/.claude-plugin"
    cp ${configs.omp} "$out/.mcp.json"
    cp ${ompManifest} "$out/.claude-plugin/plugin.json"
  '';
  ompRuntime = config.programs.ghidra.package.pyghidraRuntime;
  ompSettings = json.generate "ghidra-omp-settings.json" {
    disassembler.backend = "ghidra";
    ghidra = {
      installDir = ompRuntime.installDirectory;
      python = lib.meta.getExe' ompRuntime "ghidra-python";
    };
  };
  ompEnvironment = {
    JAVA_HOME = toString ompRuntime.jdk.home;
    PI_CONFIG_FILES = toString ompSettings;
  };
  launchers = lib.attrsets.genAttrs names (
    name:
    let
      client = cfg.clients.${name};
      spec = json.generate "ghidra-${name}-launcher.json" {
        client = name;
        inherit (client)
          command
          extraArgs
          timeoutSeconds
          startupTimeoutSeconds
          ;
        configFile = toString configs.${name};
        instructionsFile = toString cfg.instructionsFile;
        extension = if name == "pi" then toString piExtension else toString ompExtension;
        privateServer = name == "opencode" && cfg.clients.opencode.privateServer;
        runtimeEnvironment = if name == "omp" then ompEnvironment else null;
      };
      launcher = pkgs.writeShellScriptBin "ghidra-${name}" ''
        exec ${python.interpreter} ${./launch.py} ${spec} "$@"
      '';
    in
    if client.aliases == [ ] then
      launcher
    else
      pkgs.symlinkJoin {
        name = "ghidra-${name}";
        paths = [ launcher ];
        postBuild = lib.strings.concatMapStringsSep "\n" (alias: ''
          ln -s ghidra-${name} "$out/bin"/${lib.strings.escapeShellArg alias}
        '') client.aliases;
        meta.mainProgram = "ghidra-${name}";
      }
  );
  clientOptions =
    name:
    {
      enable = lib.options.mkOption {
        type = lib.types.bool;
        default = true;
        description = "Install ghidra-${name} with the connected Ghidra stack.";
      };
      aliases = lib.options.mkOption {
        type = lib.types.listOf (lib.types.strMatching "[A-Za-z0-9_][A-Za-z0-9._+-]*");
        default = [ ];
        example = [ "my-ghidra-${name}" ];
        description = ''
          Additional executable names for this launcher. Keeps ghidra-${name}.
          Names must be unique across enabled clients and their launchers.
        '';
      };
      package = lib.options.mkPackageOption pkgs name {
        nullable = true;
        default = null;
        extraDescription = ''
          Null uses the command from PATH. Select a package to pin the client.
          OpenCode needs 2.x, Pi needs 1.4+ with native MCP, and OMP needs
          native extension-package MCP discovery.
        '';
      };
      command = lib.options.mkOption {
        type = lib.types.str;
        default =
          if cfg.clients.${name}.package == null then
            name
          else
            lib.meta.getExe' cfg.clients.${name}.package name;
        defaultText = lib.options.literalExpression "the selected package executable, or the client name on PATH";
        description = "Executable, not a shell command. Put arguments in extraArgs.";
      };
      extraArgs = lib.options.mkOption {
        type = lib.types.listOf lib.types.str;
        default = [ ];
        description = "Client arguments prepended to the caller's arguments.";
      };
      servers = lib.options.mkOption {
        type = lib.types.nullOr (lib.types.listOf lib.types.str);
        default = null;
        description = ''
          Registry servers to connect. Null selects all enabled servers.
          This leaves unrelated client MCP servers alone. Same-name user and
          project entries follow the client's own precedence rules.
        '';
      };
      timeoutSeconds = lib.options.mkOption {
        type = lib.types.ints.positive;
        default = 3600;
        description = "MCP request/tool timeout in seconds.";
      };
      startupTimeoutSeconds = lib.options.mkOption {
        type = lib.types.ints.positive;
        default = 300;
        description = "MCP startup timeout in seconds for OpenCode, Codex and Claude.";
      };
      configFile = lib.options.mkOption {
        type = lib.types.path;
        readOnly = true;
        description = "Native MCP config used by the launcher.";
      };
      finalPackage = lib.options.mkOption {
        type = lib.types.package;
        readOnly = true;
        description = "ghidra-${name} launcher. Keeps the client's config, auth and state.";
      };
    }
    // lib.attrsets.optionalAttrs (name == "opencode") {
      privateServer = lib.options.mkOption {
        type = lib.types.bool;
        default = true;
        description = ''
          Use private OpenCode 2.x servers for interactive, run and API
          sessions so MCP config takes effect even with a background service.
          Disable only if you manage that service's config yourself.
        '';
      };
    }
    // lib.attrsets.optionalAttrs (name == "omp") {
      runtimeEnvironment = lib.options.mkOption {
        type = lib.types.attrsOf lib.types.str;
        readOnly = true;
        description = "JDK and OMP settings overlay for the configured Ghidra runtime.";
      };
    }
    // lib.attrsets.optionalAttrs (name == "claude") {
      desktopConfigFile = lib.options.mkOption {
        type = lib.types.path;
        readOnly = true;
        description = ''
          Claude Desktop mcpServers JSON, not an automatic install.
          Merge entries into Desktop's config and restart it. No settings are
          replaced. Runtime environment files work through registry wrappers,
          but GUI clients may not inherit shell provider credentials.
        '';
      };
    };
in
{
  options.programs.ghidra.ai = {
    clients = lib.attrsets.genAttrs names clientOptions;
    clientPackages = lib.options.mkOption {
      type = lib.types.listOf lib.types.package;
      readOnly = true;
      description = "Enabled AI launchers for platform modules to install.";
    };
  };

  config = {
    assertions =
      lib.lists.optional config.programs.ghidra.enable {
        assertion =
          let
            commands = lib.lists.concatMap (name: [ "ghidra-${name}" ] ++ cfg.clients.${name}.aliases) (
              lib.lists.filter (name: cfg.clients.${name}.enable) names
            );
          in
          builtins.length commands == builtins.length (lib.lists.unique commands);
        message = "AI client aliases must be unique across enabled clients and their ghidra-* launchers";
      }
      ++ lib.lists.concatMap (
        name:
        lib.lists.optionals (config.programs.ghidra.enable && cfg.clients.${name}.enable) [
          {
            assertion = lib.lists.all (server: builtins.hasAttr server cfg.enabledServers) (selectedNames name);
            message = "programs.ghidra.ai.clients.${name}.servers must name enabled registry servers";
          }
          {
            assertion = lib.lists.all (server: builtins.match "[A-Za-z0-9_-]+" server != null) (
              selectedNames name
            );
            message = "AI client server names must contain only letters, digits, underscores and hyphens";
          }
          {
            assertion =
              let
                normalized = map (lib.strings.replaceStrings [ "-" ] [ "_" ]) (selectedNames name);
              in
              name != "pi" || builtins.length normalized == builtins.length (lib.lists.unique normalized);
            message = "Pi MCP server names must remain unique after replacing hyphens with underscores";
          }
        ]
      ) names;
    programs.ghidra.ai = {
      clients = lib.attrsets.genAttrs names (
        name:
        {
          configFile = toString configs.${name};
          finalPackage = launchers.${name};
        }
        // lib.attrsets.optionalAttrs (name == "omp") {
          runtimeEnvironment = ompEnvironment;
        }
        // lib.attrsets.optionalAttrs (name == "claude") {
          desktopConfigFile = toString (
            json.generate "ghidra-claude-desktop.json" {
              mcpServers = stdio "claude";
            }
          );
        }
      );
      clientPackages = lib.lists.optionals config.programs.ghidra.enable (
        map (name: launchers.${name}) (lib.lists.filter (name: cfg.clients.${name}.enable) names)
      );
    };
  };
}
