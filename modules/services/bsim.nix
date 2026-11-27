{
  config,
  lib,
  ghidraPkgs,
  ...
}:
let
  pkgs = ghidraPkgs;
  cfg = config.services.ghidra-bsim;
  packages = import ../../default.nix { inherit pkgs; };
  runtimePath = lib.types.addCheck lib.types.str (
    path: lib.strings.hasPrefix "/" path && !lib.strings.hasPrefix builtins.storeDir path
  );
in
{
  options.services.ghidra-bsim = {
    enable = lib.options.mkEnableOption "Ghidra BSim support in the NixOS PostgreSQL service";
    extension = lib.options.mkPackageOption packages "ghidra-bsim-postgresql" {
      pkgsText = "ghidra-nix.packages.\${pkgs.system}";
      extraDescription = ''
        Installs lshvector, not a separate daemon. Select a matching
        services.postgresql.package yourself. This module won't upgrade
        an existing database's major version.
      '';
    };
    sslCertificate = lib.options.mkOption {
      type = runtimePath;
      description = ''
        PEM server certificate readable by PostgreSQL. BSim initially needs
        SSL, even on loopback. Provision outside Nix and configure clients
        to trust the issuing CA.
      '';
    };
    sslKey = lib.options.mkOption {
      type = runtimePath;
      description = ''
        Private key owned by PostgreSQL with mode 0600, or root-owned with
        mode 0640 and group-readable by PostgreSQL. Never use a Nix path
        literal for this secret.
      '';
    };
  };
  config = lib.modules.mkIf cfg.enable {
    assertions = [
      {
        assertion =
          lib.versions.major config.services.postgresql.package.version
          == lib.versions.major cfg.extension.postgresql.version;
        message = "services.ghidra-bsim requires an explicitly selected PostgreSQL major matching extension.postgresql (15 by default). Set services.postgresql.package for a new database, or migrate existing databases separately";
      }
    ];
    services.postgresql = {
      enable = true;
      extensions = _: [ cfg.extension ];
      settings = {
        ssl = true;
        ssl_cert_file = cfg.sslCertificate;
        ssl_key_file = cfg.sslKey;
      };
      # Preserve PostgreSQL's localhost default and caller-managed authentication
      # Initialize each schema with ghidra-bsim createdatabase URL TEMPLATE
      # The initialization role needs CREATE DATABASE and CREATE EXTENSION rights
      # Do not pre-create empty databases through ensureDatabases for this workflow
    };
  };
}
