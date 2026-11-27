{
  sigrok-cli,
  fetchFromGitHub,
  nix-update-script,
}:
sigrok-cli.overrideAttrs (
  finalAttrs: old: {
    version = "0.7.2";
    src = fetchFromGitHub {
      owner = "sigrokproject";
      repo = "sigrok-cli";
      rev = "b584f959edb788f1731d5a304badf241ac21bf65";
      hash = "sha256-KwycQcJzQmhw5/GXh2FkqJh59TDjITwrUJuaTrmlkd8=";
    };
    doCheck = false;
    doInstallCheck = false;
    passthru = (old.passthru or { }) // {
      libraries = finalAttrs.buildInputs;
      binary = "${finalAttrs.finalPackage}/bin/sigrok-cli";
      sourceArchive = finalAttrs.src;
      sourceRevision = finalAttrs.src.rev;
      updateScript = nix-update-script {
        attrPath = "rea-sigrok";
        extraArgs = [
          "--flake"
          "--version-regex=^sigrok-cli-([0-9]+[.][0-9]+[.][0-9]+)$"
          "--override-filename"
          "pkgs/tools/sigrok/package.nix"
        ];
      };
    };
  }
)
