{
  lib,
  runCommand,
  python3Packages,
  jpype1,
  ghidraSource,
}:
let
  sourceModules = import ./modules.nix;
  sourceWheel =
    package:
    package.overridePythonAttrs (old: {
      withDistOutput = true;
      doCheck = false;
      doInstallCheck = false;
      dontUsePythonImportsCheck = true;
      passthru = (old.passthru or { }) // {
        sourcePackage = package;
        # Nixpkgs-owned wheel versions follow the locked package set
        updateScript =
          if package.pname == jpype1.pname then jpype1.updateScript else ghidraSource.updateScript;
      };
      postPatch =
        (old.postPatch or "")
        + lib.strings.optionalString (package.pname == "setuptools") ''
          # These are upstream Windows launcher binaries, not Unix build products
          find setuptools -name '*.exe' -delete
        '';
    });
  wheels = {
    PyGhidra = map sourceWheel [
      jpype1
      python3Packages.packaging
      python3Packages.setuptools
      python3Packages.typing-extensions
      python3Packages.wheel
    ];
    Debugger-rmi-trace = map sourceWheel (
      with python3Packages;
      [
        protobuf
        packaging
        psutil
        setuptools
        wheel
      ]
    );
  };
  modulePaths = {
    PyGhidra = sourceModules.pyghidra;
    Debugger-rmi-trace = sourceModules.ghidratrace;
  };
  packages = lib.lists.unique (lib.lists.concatLists (lib.attrsets.attrValues wheels));
in
runCommand "ghidra-source-python-wheels"
  (finalAttrs: {
    passthru = {
      inherit ghidraSource modulePaths packages;
      inherit (ghidraSource) updateScript version src;
      projects = wheels;
      directories = lib.attrsets.mapAttrs (name: _: "${finalAttrs.finalPackage}/${name}") modulePaths;
    };
  })
  ''
    ${lib.strings.concatMapAttrsStringSep "\n" (directory: packages: ''
      mkdir -p "$out/${directory}"
      ${lib.strings.concatMapStringsSep "\n" (
        package: ''cp ${package.dist}/*.whl "$out/${directory}/"''
      ) packages}
    '') wheels}
    # Native references are compressed inside wheels and invisible to Nix's scanner
    mkdir -p "$out/nix-support"
    printf '%s\n' ${lib.strings.concatMapStringsSep " " toString packages} \
      > "$out/nix-support/wheel-inputs"
  ''
