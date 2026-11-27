{
  lib,
  stdenv,
  desktopToDarwinBundle,
  symlinkJoin,
  makeWrapper,
  python3,
  jdk25,
  ghidra,
  pyghidra,
  ghidratrace,
}:
let
  # Keep module discovery paired with a caller-selected installation
  setModuleRoot = ghidra: ''
    if [[ ! -v NIX_GHIDRAHOME ]]; then
      if [[ "$GHIDRA_INSTALL_DIR" == ${lib.escapeShellArg ghidra.installDirectory} ]]; then
        export NIX_GHIDRAHOME=${lib.escapeShellArg ghidra.moduleRoot}
      else
        export NIX_GHIDRAHOME="$GHIDRA_INSTALL_DIR/Ghidra"
      fi
    fi
  '';
  python =
    (python3.withPackages (_: [
      pyghidra
      ghidratrace
    ])).overrideAttrs
      (old: {
        passthru = (old.passthru or { }) // {
          inherit (pyghidra) version src;
          inherit (ghidra) updateScript;
          packages = { inherit pyghidra ghidratrace; };
        };
      });
  wrap =
    ghidra:
    symlinkJoin {
      name = "ghidra-pyghidra-${ghidra.version}";
      paths = [ ghidra ];
      nativeBuildInputs = [
        makeWrapper
      ]
      ++ lib.lists.optional stdenv.hostPlatform.isDarwin desktopToDarwinBundle;
      postBuild = ''
        rm -f "$out/bin/ghidra-pyghidraRun" "$out/bin/ghidra-python"
        makeWrapper ${lib.strings.escapeShellArg "${ghidra.installDirectory}/support/pyghidraRun"} "$out/bin/ghidra-pyghidraRun" \
          --set-default GHIDRA_INSTALL_DIR "${ghidra.installDirectory}" \
          --run ${lib.strings.escapeShellArg (setModuleRoot ghidra)} \
          --set JAVA_HOME_OVERRIDE ${jdk25.home} \
          --set NIX_GHIDRA_PYTHON ${lib.meta.getExe python}
        makeWrapper ${lib.meta.getExe python} "$out/bin/ghidra-python" \
          --set-default GHIDRA_INSTALL_DIR "${ghidra.installDirectory}" \
          --run ${lib.strings.escapeShellArg (setModuleRoot ghidra)} \
          --set JAVA_HOME_OVERRIDE ${jdk25.home}
        desktop="$out/share/applications/ghidra.desktop"
        if [ -f "$desktop" ]; then
          substitute "$desktop" ghidra.desktop --replace-fail 'Exec=ghidra' 'Exec=ghidra-pyghidraRun'
          mv ghidra.desktop "$desktop"
        fi
      ''
      + lib.strings.optionalString stdenv.hostPlatform.isDarwin ''
        if [ -f "$desktop" ]; then
          rm -rf "$out/Applications/Ghidra.app"
          convertDesktopFiles "$out"
        fi
      '';
      passthru = (ghidra.passthru or { }) // {
        inherit ghidra python;
        inherit (ghidra) updateScript version src;
        inherit (ghidra) installDirectory moduleRoot pythonPackages;
        packages = { inherit pyghidra ghidratrace; };
        jdk = jdk25;
        withExtensions = select: wrap (ghidra.withExtensions select);
      };
      meta = ghidra.meta // {
        mainProgram = "ghidra-pyghidraRun";
      };
    };
in
wrap ghidra
