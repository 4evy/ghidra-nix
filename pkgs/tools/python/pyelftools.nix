{
  pyelftools,
  fetchFromGitHub,
  nix-update-script,
}:
pyelftools.overrideAttrs (
  finalAttrs: old: {
    version = "0.33";
    src = fetchFromGitHub {
      owner = "eliben";
      repo = "pyelftools";
      tag = "v${finalAttrs.version}";
      hash = "sha256-NqF5A6PRl4uncwNS9j44fIV7ovlljiucvV2Msv0LK/w=";
    };
    doCheck = false;
    pythonImportsCheck = [ ];
    passthru = (old.passthru or { }) // {
      sourceArchive = finalAttrs.src;
      updateScript = nix-update-script {
        attrPath = "rea-pwntools.pyelftools";
        extraArgs = [
          "--flake"
          "--override-filename"
          "pkgs/tools/python/pyelftools.nix"
        ];
      };
    };
  }
)
