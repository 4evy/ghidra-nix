{
  config,
  lib,
  pkgs,
  ...
}:
let
  services = {
    inherit (config.services) ghidra-server ghidra-mcp;
  };
in
{
  imports = [ ./options.nix ];
  config = lib.modules.mkMerge (
    [
      {
        services = lib.attrsets.mapAttrs (name: _: {
          stateDir = lib.modules.mkDefault "${config.xdg.stateHome}/${name}";
          user = lib.modules.mkDefault config.home.username;
          group = lib.modules.mkDefault config.home.username;
        }) services;
      }
    ]
    ++ lib.attrsets.mapAttrsToList (
      name: cfg:
      lib.modules.mkIf cfg.enable {
        assertions = [
          {
            assertion = cfg.user == config.home.username;
            message = "${name} Home Manager service must run as home.username";
          }
        ];
        systemd.user.services = lib.modules.mkIf pkgs.stdenv.hostPlatform.isLinux {
          ${name} = {
            Unit.Description =
              if name == "ghidra-server" then "Ghidra repository server" else "GhidraMCP headless HTTP server";
            Service = {
              Type = "simple";
              ExecStart = toString cfg.launcher;
              Restart = "on-failure";
              RestartSec = 5;
              UMask = "0077";
              NoNewPrivileges = true;
            };
            Install.WantedBy = lib.lists.optional cfg.autoStart "default.target";
          };
        };
        launchd.agents = lib.modules.mkIf pkgs.stdenv.hostPlatform.isDarwin {
          ${name} = {
            enable = true;
            config = {
              ProgramArguments = [ (toString cfg.launcher) ];
              RunAtLoad = cfg.autoStart;
              KeepAlive = {
                SuccessfulExit = false;
                AfterInitialDemand = true;
              };
              ThrottleInterval = 5;
              Umask = 63;
            };
          };
        };
      }
    ) services
  );
}
