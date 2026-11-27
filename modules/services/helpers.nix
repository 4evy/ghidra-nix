{ lib, pkgs }:
let
  # JDK_JAVA_OPTIONS strips matching quotes but does not unescape backslashes
  javaArgument = value: "'${lib.strings.replaceStrings [ "'" ] [ "'\"'\"'" ] value}'";
  serverArgs =
    cfg:
    let
      modes = {
        password = "0";
        kerberos = "1";
        pki = "2";
        jaas = "4";
      };
    in
    [
      "-i"
      cfg.bindAddress
      "-p${toString cfg.port}"
      "-a${modes.${cfg.authentication}}"
    ]
    ++ lib.lists.optionals (cfg.advertisedHost != null) [
      "-ip"
      cfg.advertisedHost
    ]
    ++ lib.lists.optional (cfg.kerberosDomain != null) "-d${cfg.kerberosDomain}"
    ++ lib.lists.optionals (cfg.jaasConfig != null) [
      "-jaas"
      cfg.jaasConfig
    ]
    ++ lib.lists.optional (cfg.authentication == "password") "-e${toString cfg.passwordExpirationDays}"
    ++ lib.lists.optional cfg.allowNameCallback "-u"
    ++ lib.lists.optional cfg.allowAnonymous "-anonymous"
    ++ lib.lists.optional cfg.allowSSH "-ssh"
    ++ lib.lists.optional cfg.autoProvision "-autoProvision"
    ++ cfg.extraArgs
    ++ [ "${cfg.stateDir}/repositories" ];
  mcpArgs =
    cfg:
    [
      "--bind"
      cfg.bindAddress
      "--port"
      (toString cfg.port)
    ]
    ++ lib.lists.optionals (cfg.project != null) [
      "--project"
      cfg.project
    ]
    ++ lib.lists.optionals (cfg.program != null) [
      "--program"
      cfg.program
    ]
    ++ lib.lists.optionals (cfg.file != null) [
      "--file"
      cfg.file
    ]
    ++ cfg.extraArgs;
  environment =
    kind: cfg:
    {
      HOME = "${cfg.stateDir}/home";
      XDG_CONFIG_HOME = "${cfg.stateDir}/home/.config";
      XDG_CACHE_HOME = "${cfg.stateDir}/home/.cache";
      XDG_RUNTIME_DIR = "${cfg.stateDir}/runtime";
      JDK_JAVA_OPTIONS =
        "-Duser.home=${javaArgument "${cfg.stateDir}/home"}"
        + lib.strings.optionalString (
          kind == "server" && cfg.javaOptionsFile != null
        ) " @${javaArgument cfg.javaOptionsFile}";
    }
    // lib.attrsets.optionalAttrs (kind == "mcp") (
      lib.attrsets.filterAttrs (_: value: value != null) {
        GHIDRA_MCP_MAXMEM = cfg.maxMemory;
        GHIDRA_MCP_ALLOW_SCRIPTS = if cfg.allowScripts then "1" else "0";
        GHIDRA_MCP_FILE_ROOT = if cfg.fileRoot == null then cfg.stateDir else cfg.fileRoot;
        GHIDRA_MCP_PROJECT_FOLDER = cfg.projectFolder;
      }
    )
    // cfg.environment;
in
{
  launcher =
    kind: cfg:
    pkgs.writeShellScript "ghidra-${kind}-service" ''
      set -eu
      umask 077
      ${pkgs.coreutils}/bin/mkdir -p ${
        lib.strings.escapeShellArgs (
          [
            cfg.stateDir
            "${cfg.stateDir}/home"
            "${cfg.stateDir}/home/.config"
            "${cfg.stateDir}/home/.cache"
            "${cfg.stateDir}/projects"
            "${cfg.stateDir}/runtime"
          ]
          ++ lib.lists.optional (kind == "server") "${cfg.stateDir}/repositories"
        )
      }
      ${lib.strings.concatMapAttrsStringSep "\n" (
        name: value: "export ${lib.strings.escapeShellArg "${name}=${value}"}"
      ) (environment kind cfg)}
      ${lib.strings.optionalString (cfg.environmentFile != null) ''
        set -a
        . ${lib.strings.escapeShellArg cfg.environmentFile}
        set +a
      ''}
      cd ${lib.strings.escapeShellArg cfg.stateDir}
      exec ${
        lib.strings.escapeShellArgs (
          [ (lib.meta.getExe cfg.package) ] ++ (if kind == "server" then serverArgs cfg else mcpArgs cfg)
        )
      }
    '';
  assertions = server: mcp: [
    {
      assertion = !server.enable || server.authentication != "kerberos" || server.kerberosDomain != null;
      message = "services.ghidra-server.kerberosDomain is required for Kerberos authentication";
    }
    {
      assertion = !server.enable || server.authentication != "jaas" || server.jaasConfig != null;
      message = "services.ghidra-server.jaasConfig is required for JAAS authentication";
    }
    {
      assertion = !server.enable || server.authentication != "pki" || server.javaOptionsFile != null;
      message = "services.ghidra-server PKI requires javaOptionsFile with -Dghidra.cacerts";
    }
    {
      assertion =
        !server.enable
        || builtins.elem server.bindAddress [
          "127.0.0.1"
          "::1"
          "localhost"
        ]
        || server.javaOptionsFile != null;
      message = "services.ghidra-server non-loopback binding requires javaOptionsFile configuring TLS";
    }
    {
      assertion = !mcp.enable || mcp.program == null || mcp.project != null;
      message = "services.ghidra-mcp.program requires an existing project";
    }
    {
      assertion =
        !mcp.enable
        || builtins.elem mcp.bindAddress [
          "127.0.0.1"
          "::1"
          "localhost"
        ]
        || mcp.environmentFile != null;
      message = "services.ghidra-mcp non-loopback binding requires environmentFile containing GHIDRA_MCP_AUTH_TOKEN";
    }
  ];
}
