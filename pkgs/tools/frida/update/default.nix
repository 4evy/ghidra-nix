{
  lib,
  writeShellApplication,
  nix-update-script,
  nix,
  python315,
  git,
}:
let
  python = python315.withPackages (ps: [ ps.requests ]);
in
lib.getExe (writeShellApplication {
  name = "update-frida";
  runtimeInputs = [
    nix
    python
    git
  ];
  text = ''
    ${
      lib.escapeShellArgs (nix-update-script {
        attrPath = "frida-core";
        extraArgs = [
          "--flake"
          "--src-only"
          "--override-filename"
          "pkgs/tools/frida/source.nix"
        ];
      })
    } "$@"
    ${python.interpreter} ${./sync.py} ${builtins.head (nix-update-script { })}
  '';
})
