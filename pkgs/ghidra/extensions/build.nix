{
  lib,
  stdenv,
  newScope,
  ghidra-extensions,
  ghidra,
  writeText,
}:
let
  upstream = ghidra-extensions.override {
    inherit ghidra;
    callPackage = newScope {
      jdk25 = ghidra.jdk;
      gradle_9 = ghidra.gradle;
    };
  };
  buildGhidraExtension = lib.customisation.extendMkDerivation {
    # newScope retains the project's signing stdenv and shared helpers
    constructDrv = upstream.buildGhidraExtension;
    extendDrvArgs = finalAttrs: args: {
      doCheck = false;
      doInstallCheck = false;
      enableParallelBuilding = args.enableParallelBuilding or (!stdenv.hostPlatform.isDarwin);
      gradleFlags =
        (args.gradleFlags or [ ])
        ++ [
          "-PGHIDRA_INSTALL_DIR=${ghidra.installDirectory}"
          "--init-script"
          "${../gradle/tests.gradle}"
        ]
        ++ lib.lists.optionals stdenv.hostPlatform.isDarwin [
          "--max-workers=1"
          "--init-script"
          "${../gradle/darwin/javac.gradle}"
          "-PNIX_JAVAC=${ghidra.jdk}/bin/javac"
        ];
      passthru = (args.passthru or { }) // {
        inherit ghidra;
        moduleRoot = "${finalAttrs.finalPackage}/lib/ghidra/Ghidra";
      };
    };
  };
  buildGhidraScripts = lib.customisation.extendMkDerivation {
    constructDrv = stdenv.mkDerivation;
    extendDrvArgs =
      finalAttrs:
      {
        pname,
        meta ? { },
        passthru ? { },
        ...
      }:
      {
        doCheck = false;
        doInstallCheck = false;
        installPhase =
          let
            properties = writeText "${pname}-extension.properties" (
              lib.generators.toKeyValue { } {
                name = pname;
                description = meta.description or "";
                author = "";
                createdOn = "";
                version = ghidra.version;
              }
            );
          in
          ''
            runHook preInstall
            root="$out/lib/ghidra/Ghidra/Extensions/${pname}"
            mkdir -p "$root"
            cp -r . "$root/ghidra_scripts"
            touch "$root/Module.manifest" "$root/.dbDirLock"
            cp ${properties} "$root/extension.properties"
            runHook postInstall
          '';
        passthru = passthru // {
          inherit ghidra;
          moduleRoot = "${finalAttrs.finalPackage}/lib/ghidra/Ghidra";
        };
        meta = {
          inherit (ghidra.meta) platforms;
        }
        // meta;
      };
  };
in
{
  inherit buildGhidraExtension buildGhidraScripts;
}
