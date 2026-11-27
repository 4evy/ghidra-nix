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
  imports = [
    ./options.nix
    ./bsim.nix
  ];
  options.services = {
    ghidra-server.openFirewall = lib.options.mkEnableOption "the server's three TCP ports in the firewall";
    ghidra-mcp.openFirewall = lib.options.mkEnableOption "the MCP TCP port in the firewall";
  };
  config = lib.modules.mkMerge (
    [
      {
        services = lib.attrsets.mapAttrs (name: _: {
          stateDir = lib.modules.mkDefault "/var/lib/${name}";
          user = lib.modules.mkDefault name;
          group = lib.modules.mkDefault name;
        }) services;
        assertions = helper.assertions server mcp;
        networking.firewall.allowedTCPPorts =
          lib.lists.optionals (server.enable && server.openFirewall) [
            server.port
            (server.port + 1)
            (server.port + 2)
          ]
          ++ lib.lists.optional (mcp.enable && mcp.openFirewall) mcp.port;
      }
    ]
    ++ lib.attrsets.mapAttrsToList (
      name: kind:
      let
        cfg = config.services.${name};
      in
      lib.modules.mkIf cfg.enable {
        users.users = lib.modules.mkIf (cfg.user == name) {
          ${name} = {
            isSystemUser = true;
            group = cfg.group;
            home = "${cfg.stateDir}/home";
          };
        };
        users.groups = lib.modules.mkIf (cfg.group == name) { ${name} = { }; };
        systemd.tmpfiles.settings.${name}.${cfg.stateDir}.d = {
          mode = "0700";
          user = cfg.user;
          group = cfg.group;
        };
        systemd.services.${name} = {
          description =
            if kind == "server" then "Ghidra repository server" else "GhidraMCP headless HTTP server";
          wantedBy = lib.lists.optional cfg.autoStart "multi-user.target";
          wants = [ "network-online.target" ];
          after = [ "network-online.target" ];
          serviceConfig = {
            Type = "simple";
            User = cfg.user;
            Group = cfg.group;
            ExecStart = helper.launcher kind cfg;
            Restart = "on-failure";
            RestartSec = 5;
            UMask = "0077";
            NoNewPrivileges = true;
            PrivateTmp = true;
          };
        };
      }
    ) services
  );
}
