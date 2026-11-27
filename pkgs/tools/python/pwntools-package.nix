{
  pwntools,
  pyelftools,
  unicorn,
  fetchPypi,
  nix-update-script,
}:
(pwntools.override { inherit pyelftools unicorn; }).overrideAttrs (
  finalAttrs: old: {
    # Keep a local update target for the current upstream release
    version = "4.15.1";
    src = fetchPypi {
      pname = "pwntools";
      inherit (finalAttrs) version;
      hash = "sha256-fWGq2QV81Vdx2jBuO6P4DU1B7y6n/6LvFci/+s7Sc6I=";
    };
    pythonImportsCheck = [ ];
    passthru = (old.passthru or { }) // {
      inherit pyelftools unicorn;
      sourceArchive = finalAttrs.src;
      updateScript = nix-update-script {
        attrPath = "rea-pwntools.pwntools";
        extraArgs = [
          "--flake"
          "--override-filename"
          "pkgs/tools/python/pwntools-package.nix"
        ];
      };
    };
  }
)
