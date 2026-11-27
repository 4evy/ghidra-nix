{
  lib,
  ghidraSource,
  postgresql_15,
  withDarwinSigning,
}:
let
  postgresql = postgresql_15;
in
postgresql.pkgs.callPackage (
  { postgresqlBuildExtension }:
  withDarwinSigning (postgresqlBuildExtension {
    pname = "ghidra-bsim-lshvector";
    inherit (ghidraSource) version src;

    postUnpack = ''
      sourceRoot="$sourceRoot/Ghidra/Features/BSim/src/lshvector"
    '';

    # Upstream stages these files together before invoking PGXS
    postPatch = ''
      cp c/* .
      mv Makefile.lshvector Makefile
    '';

    makeFlags = [ "PG_CONFIG=${postgresql.pg_config}/bin/pg_config" ];
    enableUpdateScript = false;
    doCheck = false;
    doInstallCheck = false;

    passthru = {
      inherit postgresql;
      inherit ghidraSource;
      inherit (ghidraSource) updateScript;
    };

    meta = {
      description = "Ghidra BSim locality-sensitive hashing PostgreSQL extension";
      homepage = "https://github.com/NationalSecurityAgency/ghidra";
      license = lib.licenses.asl20;
      platforms = [
        "x86_64-linux"
        "aarch64-linux"
        "aarch64-darwin"
      ];
    };
  })
) { }
