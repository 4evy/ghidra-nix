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
          stateDir = lib.modules.mkDefault "/var/lib/${name}";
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
            assertion = cfg.user != "root";
            message = "${name} must run as an existing non-root Darwin account";
          }
        ];
        system.activationScripts.launchd.text = lib.modules.mkBefore ''
          /usr/bin/id ${lib.strings.escapeShellArg cfg.user} >/dev/null
          /usr/bin/install -d -m 0700 -o ${lib.strings.escapeShellArg cfg.user} -g ${lib.strings.escapeShellArg cfg.group} ${lib.strings.escapeShellArg cfg.stateDir}
        '';
        launchd.daemons.${name}.serviceConfig = {
          ProgramArguments = [ (toString (helper.launcher kind cfg)) ];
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
