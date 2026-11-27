{
  pkgs,
  callPackage,
  ghidraPackages,
  tools,
}:
let
  inherit (ghidraPackages) ghidra;
  reaGhidra = callPackage ./ghidra.nix {
    inherit ghidra;
    extensions = [
      ghidraPackages.ghidra-allegrex
      ghidraPackages.ghidra-gamecube-loader
    ];
  };
  reaTools = callPackage ./tools.nix {
    inherit pkgs;
    apktool = tools.apktool-source;
    jadx = tools.jadx-headless-mcp;
    wabt = tools.rea-wabt;
    sigrok = tools.rea-sigrok;
    pwntoolsPython = tools.rea-pwntools;
    pwndbg = tools.rea-pwndbg;
    inherit (tools) kuna wakaru;
  };
  rea = callPackage ./package.nix {
    evmoleWasm = tools.evmole-wasm;
    nodePty = tools.node-pty;
    openpgpNode = tools.openpgp-source;
    rolldownBinding = tools.rolldown-binding;
    zipJs = tools.zip-js;
    frida = tools.frida-node;
    ghidra = reaGhidra;
    runtimeInputs = reaTools.packages;
    toolEnvironment = reaTools.environment;
  };
in
{
  inherit rea;
  rea-ghidra = reaGhidra;
  rea-cutter = callPackage ./cutter.nix {
    inherit rea;
    cutter = tools.cutter-compatible;
  };
  rea-ghidra-nativeaot = callPackage ./nativeaot.nix {
    inherit ghidra;
    ghidraNativeaot = ghidraPackages.ghidra-nativeaot;
    inherit rea;
  };
}
