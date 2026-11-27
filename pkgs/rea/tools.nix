{
  pkgs,
  jadx,
  apktool,
  wabt,
  sigrok,
  kuna,
  pwntoolsPython,
  wakaru ? null,
  pwndbg ? null,
}:
let
  inherit (pkgs) lib stdenv;
  linux = stdenv.hostPlatform.isLinux;
  x64Linux = stdenv.hostPlatform.system == "x86_64-linux";
  command = package: name: "${lib.attrsets.getBin package}/bin/${name}";
  tool = package: environment: {
    inherit package environment;
    onPath = true;
  };
  linuxTool = package: environment: tool (if linux then package else null) environment;
  executable = variable: name: package: { ${variable} = command package name; };
  catalog = {
    jadx = tool jadx (package: {
      REA_JADX_MCP_JAR = package.jar;
    });
    wabt = tool wabt (package: {
      REA_WABT_BIN_DIRECTORY = package.binDirectory or "${lib.attrsets.getBin package}/bin";
    });
    kuna = tool kuna (executable "REA_KUNA_COMMAND" "kuna");
    pwntools = linuxTool pwntoolsPython (executable "REA_PWNTOOLS_PYTHON" "python3");
    binutils = linuxTool pkgs.binutils (executable "REA_OBJDUMP_COMMAND" "objdump");
    gdb = linuxTool pkgs.gdb (executable "REA_GDB_COMMAND" "gdb");
    rizin = linuxTool pkgs.rizin (executable "REA_RIZIN_COMMAND" "rizin");
    apktool = linuxTool apktool (executable "REA_APKTOOL_COMMAND" "apktool");
    adb = linuxTool pkgs.android-tools (executable "REA_ADB_PATH" "adb");
    binwalk = linuxTool pkgs.binwalk (executable "REA_BINWALK_COMMAND" "binwalk");
    unblob = linuxTool pkgs.unblob (executable "REA_UNBLOB_COMMAND" "unblob");
    wireshark = linuxTool pkgs.wireshark-cli (package: {
      REA_TSHARK_COMMAND = command package "tshark";
      REA_CAPINFOS_COMMAND = command package "capinfos";
    });
    sigrok = linuxTool sigrok (executable "REA_SIGROK_COMMAND" "sigrok-cli");
    mitmproxy = linuxTool pkgs.mitmproxy (executable "REA_MITMDUMP_COMMAND" "mitmdump");
    limits = linuxTool pkgs.util-linux (
      package:
      lib.attrsets.genAttrs [
        "REA_FIRMWARE_PRLIMIT_COMMAND"
        "REA_EVM_PRLIMIT_COMMAND"
        "REA_TSHARK_PRLIMIT_COMMAND"
        "REA_SIGROK_PRLIMIT_COMMAND"
      ] (_: command package "prlimit")
    );
    wakaru = tool (if x64Linux then wakaru else null) (package: {
      REA_WAKARU_COMMAND = package.binary;
    });
    pwndbg =
      (linuxTool pwndbg (package: {
        # REA needs bare GDB, not the launcher which already loads Pwndbg
        REA_PWNDBG_GDB = lib.meta.getExe package.gdb;
        REA_PWNDBG_GDBINIT = package.gdbinit;
        REA_PWNDBG_VENV_PATH = package.venvPath;
      }))
      // {
        onPath = false;
      };
  };
  # Preserve the package's existing PATH order, including tools with no launcher
  order = [
    "jadx"
    "wabt"
    "kuna"
    "pwntools"
    "binutils"
    "gdb"
    "rizin"
    "apktool"
    "adb"
    "binwalk"
    "unblob"
    "wireshark"
    "sigrok"
    "mitmproxy"
    "limits"
    "wakaru"
    "pwndbg"
  ];
  select =
    selection:
    let
      names = builtins.filter (name: selection.${name} != null) order;
    in
    {
      packages = map (name: selection.${name}) (builtins.filter (name: catalog.${name}.onPath) names);
      environment =
        lib.lists.foldl' (
          environment: name: environment // catalog.${name}.environment selection.${name}
        ) { } names
        // lib.attrsets.optionalAttrs (selection.wakaru != null && selection.limits != null) {
          REA_JAVASCRIPT_PRLIMIT_COMMAND = command selection.limits "prlimit";
        };
    };
  defaults = select (lib.attrsets.mapAttrs (_: descriptor: descriptor.package) catalog);
in
{
  inherit catalog select;
  inherit (defaults) packages environment;
}
