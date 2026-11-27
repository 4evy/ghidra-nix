{
  lib,
  writeShellApplication,
  nix-update-script,
  nix,
  python315,
  git,
}:
lib.getExe (writeShellApplication {
  name = "update-jadx-headless-mcp";
  runtimeInputs = [
    nix
    python315
    git
  ];
  text = ''
    ${
      lib.escapeShellArgs (nix-update-script {
        attrPath = "jadx-headless-mcp";
        extraArgs = [
          "--flake"
          "--src-only"
        ];
      })
    } "$@"
    ${python315.interpreter} ${./sync.py} ${builtins.head (nix-update-script { })}
  '';
})
