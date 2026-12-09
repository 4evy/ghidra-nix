{ config, lib, ... }:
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
          stateDir = lib.modules.mkDefault "/var/lib/${name}";
        }) services;
      }
    ]
    ++ lib.attrsets.mapAttrsToList (
      name: cfg:
      lib.modules.mkIf cfg.enable {
        assertions = [
          {
            assertion = cfg.user != "root";
            message = "${name} must run as an existing non-root Darwin account";
          }
        ];
        system.activationScripts.launchd.text = lib.modules.mkBefore ''
          /usr/bin/id ${lib.strings.escapeShellArg cfg.user} >/dev/null
          /usr/bin/install -d -m 0700 -o ${lib.strings.escapeShellArg cfg.user} -g ${lib.strings.escapeShellArg cfg.group} ${lib.strings.escapeShellArg cfg.stateDir}
        '';
        launchd.daemons.${name}.serviceConfig = {
          ProgramArguments = [ (toString cfg.launcher) ];
          UserName = cfg.user;
          GroupName = cfg.group;
          RunAtLoad = cfg.autoStart;
          KeepAlive = {
            SuccessfulExit = false;
            AfterInitialDemand = true;
          };
          ThrottleInterval = 5;
          Umask = 63;
          StandardOutPath = "${cfg.stateDir}/stdout.log";
          StandardErrorPath = "${cfg.stateDir}/stderr.log";
        };
      }
    ) services
  );
}
