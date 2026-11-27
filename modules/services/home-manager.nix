{
  config,
  lib,
  pkgs,
  ...
}:
let
  helper = pkgs.callPackage ./helpers.nix { inherit lib; };
  server = config.services.ghidra-server;
  mcp = config.services.ghidra-mcp;
  services = {
    ghidra-server = "server";
    ghidra-mcp = "mcp";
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
        assertions = helper.assertions server mcp;
      }
    ]
    ++ lib.attrsets.mapAttrsToList (
      name: kind:
      let
        cfg = config.services.${name};
      in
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
              if kind == "server" then "Ghidra repository server" else "GhidraMCP headless HTTP server";
            Service = {
              Type = "simple";
              ExecStart = toString (helper.launcher kind cfg);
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
              ProgramArguments = [ (toString (helper.launcher kind cfg)) ];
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
