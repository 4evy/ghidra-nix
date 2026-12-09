{
  lib,
  writeShellApplication,
  nix-update-script,
  nix,
  python315,
}:
lib.getExe (writeShellApplication {
  name = "update-aapt2";
  runtimeInputs = [
    nix
    python315
  ];
  text = ''
    ${
      lib.escapeShellArgs (nix-update-script {
        attrPath = "apktool-source.aapt2Source";
        extraArgs = [
          "--flake"
          "--src-only"
        ];
      })
    } "$@"
    ${python315.interpreter} ${./sources.py} ${builtins.head (nix-update-script { })}
  '';
})
