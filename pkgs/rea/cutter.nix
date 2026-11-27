{
  lib,
  runCommand,
  symlinkJoin,
  makeWrapper,
  cutter,
  rea,
}:
let
  inherit (cutter) rizin;
  plugin =
    runCommand "rea-cutter-plugin"
      {
        inherit (rea) version src;
        passthru = {
          inherit rea;
          inherit (rea) updateScript;
        };
      }
      ''
        install -Dm644 ${rea.src}/bridge/cutter/rea_bridge.py \
          "$out/share/rizin/cutter/plugins/python/rea_bridge.py"
        install -Dm644 ${rea.src}/LICENSE \
          "$out/share/licenses/rea-cutter-plugin/LICENSE"
      '';
in
symlinkJoin {
  name = "rea-cutter-${cutter.version}";
  paths = [
    cutter
    rizin
    plugin
  ];
  nativeBuildInputs = [ makeWrapper ];
  postBuild = ''
    wrapProgram "$out/bin/cutter" \
      --set NIX_RZ_PREFIX "$out" \
      --prefix XDG_DATA_DIRS : "$out/share"
  '';
  passthru = {
    inherit
      cutter
      rizin
      plugin
      rea
      ;
    inherit (rea) updateScript;
    inherit (cutter) version;
    inherit (rea) src;
  };
  meta = cutter.meta // {
    description = "Cutter with REA's local authenticated analysis bridge";
    license = [
      lib.licenses.gpl3Only
      lib.licenses.mit
    ];
    platforms = [
      "x86_64-linux"
      "aarch64-linux"
    ];
  };
}
