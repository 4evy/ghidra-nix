{
  lib,
  writeShellApplication,
  curl,
  python315,
}:
[
  (lib.getExe (writeShellApplication {
    name = "update-ghidra-jpype";
    runtimeInputs = [ curl ];
    text = ''
      curl --fail --silent --show-error https://pypi.org/pypi/JPype1/json \
        | ${python315.interpreter} ${./update-jpype.py} pkgs/ghidra/python/jpype.nix
    '';
  }))
]
