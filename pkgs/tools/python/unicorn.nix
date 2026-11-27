{
  unicorn,
  fetchFromGitHub,
  nix-update-script,
}:
unicorn.overrideAttrs (
  finalAttrs: old: {
    version = "2.1.4";
    src = fetchFromGitHub {
      owner = "unicorn-engine";
      repo = "unicorn";
      tag = finalAttrs.version;
      hash = "sha256-jEQXjYlLUdKrKPL4XfSbixn2KWJlNG7IYQveF4jDgl4=";
    };
    # Restore the MIPS delay-slot initialization fix lost in Unicorn 2.1.4
    patches = (old.patches or [ ]) ++ [ ../pwndbg/unicorn-mips-delay-slot.patch ];
    doCheck = false;
    passthru = (old.passthru or { }) // {
      sourceArchive = finalAttrs.src;
      updateScript = nix-update-script {
        attrPath = "rea-pwntools.unicornLibrary";
        extraArgs = [
          "--flake"
          "--override-filename"
          "pkgs/tools/python/unicorn.nix"
        ];
      };
    };
  }
)
