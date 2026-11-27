{ lib, pkgs }:
{
  name,
  package,
  environment ? { },
  environmentDefaults ? { },
  extraPackages ? [ ],
}:
let
  environmentFlags =
    flag: values:
    lib.lists.concatLists (
      lib.attrsets.mapAttrsToList (variable: value: [
        flag
        variable
        value
      ]) values
    );
  flags =
    environmentFlags "--set" environment
    ++ environmentFlags "--set-default" (
      removeAttrs environmentDefaults (builtins.attrNames environment)
    )
    ++ lib.lists.optionals (extraPackages != [ ]) [
      "--prefix"
      "PATH"
      ":"
      (lib.strings.makeBinPath extraPackages)
    ];
in
if flags == [ ] then
  package
else
  pkgs.symlinkJoin {
    inherit name;
    paths = [ package ];
    nativeBuildInputs = [
      pkgs.makeBinaryWrapper
    ]
    ++ lib.lists.optional pkgs.stdenv.hostPlatform.isDarwin pkgs.desktopToDarwinBundle;
    postBuild = ''
      for command in ${lib.strings.escapeShellArg "${package}/bin"}/*; do
        if [ -f "$command" ] && [ -x "$command" ]; then
          binary="''${command##*/}"
          rm -f "$out/bin/$binary"
          makeWrapper "$command" "$out/bin/$binary" ${lib.strings.escapeShellArgs flags}
        fi
      done
    ''
    + lib.strings.optionalString pkgs.stdenv.hostPlatform.isDarwin ''
      # Recreate desktop-derived launchers against this output
      if [ -d "$out/share/applications" ]; then
        rm -rf "$out/Applications"
        convertDesktopFiles "$out"
      fi
    '';
    # The wrapper has one output, regardless of the input package's outputs
    meta = removeAttrs (package.meta or { }) [ "outputsToInstall" ];
    passthru = package.passthru or { };
  }
