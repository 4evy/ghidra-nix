{
  config,
  lib,
  pkgs,
  ghidraPackages,
  ...
}:
let
  helper = pkgs.callPackage ./helpers.nix { inherit lib; };
  absolutePath = lib.types.addCheck lib.types.str (lib.strings.hasPrefix "/");
  runtimePath = lib.types.addCheck absolutePath (path: !lib.strings.hasPrefix builtins.storeDir path);
  common = kind: name: package: {
    enable = lib.options.mkEnableOption name;
    package = lib.options.mkPackageOption ghidraPackages package {
      pkgsText = "ghidra-nix.packages.\${pkgs.system}";
      extraDescription = lib.strings.optionalString (package == "ghidra-mcp-headless") ''
        Defaults to programs.ghidra's selected installation, JDK and
        extensions, adding the MCP server extension when needed.
        An explicit service package overrides this selection.
      '';
    };
    launcher = lib.options.mkOption {
      type = lib.types.package;
      readOnly = true;
      internal = true;
      default = helper.launcher kind config.services."ghidra-${kind}";
      description = "Service entry point with the configured environment and arguments.";
    };
    stateDir = lib.options.mkOption {
      type = runtimePath;
      description = ''
        Writable state directory owned by the service user. Holds home,
        projects, and runtime data. Keep it short enough for Unix socket
        path limits.
      '';
    };
    user = lib.options.mkOption {
      type = lib.types.str;
      description = ''
        Service account. NixOS creates the default account. Darwin needs an
        existing non-root account with write access to stateDir.
        Home Manager always uses its home user.
      '';
    };
    group = lib.options.mkOption {
      type = lib.types.str;
      description = "Service group. Must already exist on Darwin.";
    };
    autoStart = lib.options.mkOption {
      type = lib.types.bool;
      default = true;
      description = "Start at boot, or at login with Home Manager.";
    };
    environment = lib.options.mkOption {
      type = lib.types.addCheck (lib.types.attrsOf lib.types.str) (
        value: builtins.all lib.strings.isValidPosixName (builtins.attrNames value)
      );
      default = { };
      description = ''
        Non-secret service environment. Values enter the Nix store.
        Put credentials in environmentFile.
      '';
    };
    environmentFile = lib.options.mkOption {
      type = lib.types.nullOr runtimePath;
      default = null;
      description = ''
        Runtime POSIX shell file sourced after environment, with automatic
        export. Put GHIDRA_MCP_AUTH_TOKEN here. It runs as the service user,
        so don't let untrusted users write it. Nix never reads or stores
        its contents.
      '';
    };
    extraArgs = lib.options.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [ ];
      description = "Extra upstream arguments, without secrets.";
    };
  };
in
{
  options.services = {
    ghidra-server = common "server" "the Ghidra repository server" "ghidra-server" // {
      bindAddress = lib.options.mkOption {
        type = lib.types.str;
        default = "127.0.0.1";
        description = ''
          Interface address (-i), not a wildcard. Non-loopback binds need a
          TLS keystore in javaOptionsFile.
        '';
      };
      advertisedHost = lib.options.mkOption {
        type = lib.types.nullOr lib.types.str;
        default = null;
        description = "Advertised RMI hostname (-ip). Falls back to bindAddress.";
      };
      port = lib.options.mkOption {
        type = lib.types.ints.between 1 65533;
        default = 13100;
        description = "Base TCP port. Also uses the next two ports.";
      };
      authentication = lib.options.mkOption {
        type = lib.types.enum [
          "password"
          "kerberos"
          "pki"
          "jaas"
        ];
        default = "password";
        description = ''
          Authentication mode (-a0, -a1, -a2, or -a4). Manage users with
          ghidra-server-admin against stateDir/repositories, not in Nix.
        '';
      };
      kerberosDomain = lib.options.mkOption {
        type = lib.types.nullOr lib.types.str;
        default = null;
        description = "Active Directory domain for Kerberos (-d).";
      };
      jaasConfig = lib.options.mkOption {
        type = lib.types.nullOr runtimePath;
        default = null;
        description = "Runtime JAAS config for jaas authentication.";
      };
      passwordExpirationDays = lib.options.mkOption {
        type = lib.types.ints.unsigned;
        default = 1;
        description = "Initial/reset password lifetime in days (-e). Zero disables expiry.";
      };
      allowNameCallback = lib.options.mkEnableOption "the upstream username login callback (-u)";
      allowAnonymous = lib.options.mkEnableOption "anonymous access to repositories permitting it (-anonymous)";
      allowSSH = lib.options.mkEnableOption "SSH-key authentication in password or Kerberos mode (-ssh)";
      autoProvision = lib.options.mkEnableOption "automatic user provisioning (-autoProvision)";
      javaOptionsFile = lib.options.mkOption {
        type = lib.types.nullOr runtimePath;
        default = null;
        description = ''
          Java argument file (JDK_JAVA_OPTIONS=@file). For remote TLS, set
          -Dghidra.keystore=/private/server.p12 and -Dghidra.password=...
          here. PKI also needs -Dghidra.cacerts=/private/ca.pem.
          Use Java argument-file quoting and restrict reads to the service
          account. Only the path enters the environment and launcher.
        '';
      };
    };
    ghidra-mcp = common "mcp" "the GhidraMCP headless HTTP server" "ghidra-mcp-headless" // {
      bindAddress = lib.options.mkOption {
        type = lib.types.str;
        default = "127.0.0.1";
        description = ''
          HTTP bind address (--bind). Upstream requires GHIDRA_MCP_AUTH_TOKEN
          in environmentFile for non-loopback binds. Use a tunnel or TLS
          proxy for remote access.
        '';
      };
      port = lib.options.mkOption {
        type = lib.types.ints.between 1 65535;
        default = 8089;
        description = ''
          HTTP port (--port). Startup fails if it can't bind, even if the
          Unix socket works.
        '';
      };
      maxMemory = lib.options.mkOption {
        type = lib.types.strMatching "[1-9][0-9]*[kKmMgG]?";
        default = "4G";
        description = "JVM heap limit (GHIDRA_MCP_MAXMEM).";
      };
      project = lib.options.mkOption {
        type = lib.types.nullOr lib.types.str;
        default = null;
        description = ''
          Existing writable project path including its name, or a ghidra://
          URL (--project). Doesn't create projects. Leave unset to open or
          create one through the API in stateDir/projects. Put shared-server
          credentials in environmentFile as GHIDRA_SERVER_USER and
          GHIDRA_SERVER_PASSWORD.
        '';
      };
      program = lib.options.mkOption {
        type = lib.types.nullOr lib.types.str;
        default = null;
        description = "Program to open inside project at startup (--program).";
      };
      file = lib.options.mkOption {
        type = lib.types.nullOr absolutePath;
        default = null;
        description = "Binary to import at startup (--file).";
      };
      allowScripts = lib.options.mkEnableOption "arbitrary Java script execution in the MCP process";
      fileRoot = lib.options.mkOption {
        type = lib.types.nullOr absolutePath;
        default = null;
        description = ''
          File endpoint confinement root (GHIDRA_MCP_FILE_ROOT). Falls back
          to stateDir. environmentFile can override it.
        '';
      };
      projectFolder = lib.options.mkOption {
        type = lib.types.nullOr lib.types.str;
        default = null;
        description = "Project folder scope (GHIDRA_MCP_PROJECT_FOLDER).";
      };
    };
  };

  config.assertions = helper.assertions config.services.ghidra-server config.services.ghidra-mcp;
}
