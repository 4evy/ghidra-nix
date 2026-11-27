{
  lib,
  jdk25,
  python3,
  pythonPackages,
}:
let
  # Public Unix launchers in the pinned RuntimeScripts distribution
  executables = lib.trivial.importJSON ./launchers.json;
  python = python3.withPackages (_: [
    pythonPackages.pyghidra
    pythonPackages.ghidratrace
  ]);
in
{
  inherit executables;
  postFixup = ''
    root="$out/lib/ghidra"
    mkdir -p "$out/bin"
    ${lib.strings.concatMapAttrsStringSep "\n" (name: relative: ''
      ln -s "$root/"${lib.strings.escapeShellArg relative} "$out/bin/"${lib.strings.escapeShellArg name}
    '') executables}
    wrapProgram "$root/support/launch.sh" \
      --set-default NIX_GHIDRAHOME "$root/Ghidra" \
      --prefix PATH : ${lib.strings.makeBinPath [ jdk25 ]}
    wrapProgram "$root/support/pyghidraRun" \
      --set-default NIX_GHIDRAHOME "$root/Ghidra" \
      --set-default NIX_GHIDRA_PYTHON ${lib.meta.getExe python}
  '';
}
