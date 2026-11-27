{
  pkgs,
  callPackage,
  withDarwinSigning,
}:
let
  # Preserve the Python interpreter's own override interface
  toolsPython = import ./python/pwntools.nix {
    inherit (pkgs)
      lib
      python3
      fetchFromGitHub
      fetchPypi
      nix-update-script
      ;
    unicorn = withDarwinSigning pkgs.unicorn;
    inherit withDarwinSigning;
  };
  fridaCore = callPackage ./frida/core.nix { };
in
{
  cutter-compatible = callPackage ./cutter/package.nix { };
  opencode-compatible = callPackage ./opencode/package.nix { };
  jadx-headless-mcp = callPackage ./jadx/package.nix { };
  apktool-source = callPackage ./apktool/package.nix { };
  evmole-wasm = callPackage ./evmole/package.nix { };
  frida-core = fridaCore;
  frida-node = callPackage ./frida/package.nix { inherit fridaCore; };
  node-pty = callPackage ./node-pty/package.nix { };
  rolldown-binding = callPackage ./rolldown/package.nix { };
  zip-js = callPackage ./zip-js/package.nix { };
  openpgp-source = callPackage ./openpgp/package.nix { };
  rea-wabt = callPackage ./wabt/package.nix { };
  rea-sigrok = callPackage ./sigrok/package.nix { };
  kuna = callPackage ./kuna/package.nix { };
  wakaru = callPackage ./wakaru/package.nix { };
  rea-pwntools = (toolsPython.withPackages (python: [ python.pwntools ])).overrideAttrs (old: {
    passthru = (old.passthru or { }) // {
      inherit (toolsPython.pwntools) version src;
    };
  });
  rea-pwndbg = callPackage ./pwndbg/package.nix { python3 = toolsPython; };
}
