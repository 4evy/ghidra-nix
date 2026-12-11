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
    if [ "$#" -lt 1 ]; then
      echo "usage: update-aapt2 AOSP_TAG [NIX_UPDATE_ARGS...]" >&2
      exit 2
    fi
    aosp_tag=$1
    shift
    ${
      lib.escapeShellArgs (nix-update-script {
        attrPath = "apktool-source.aapt2Source";
        extraArgs = [
          "--flake"
          "--src-only"
        ];
      })
    } "$@"
    ${python315.interpreter} ${./sources.py} "$aosp_tag"
  '';
})
