{
  lib,
  stdenvNoCC,
  unzip,
  fetchurl,
  ghidra,
}:
{
  version,
  ghidraVersion,
  url,
  hash,
  archiveDirectory,
  exclude ? [ ],
  postInstall ? "",
}:
sourcePackage:
# Keep source builds available when either version moves ahead of the ZIP pin
if sourcePackage.version != version || ghidra.version != ghidraVersion then
  sourcePackage
else
  stdenvNoCC.mkDerivation (finalAttrs: {
    inherit (sourcePackage) pname version;
    releaseArchive = fetchurl { inherit url hash; };
    nativeBuildInputs = [ unzip ];
    dontUnpack = true;
    dontConfigure = true;
    dontBuild = true;

    installPhase = ''
      runHook preInstall
      extensions="$out/lib/ghidra/Ghidra/Extensions"
      mkdir -p "$extensions"
      unzip -q "$releaseArchive" -d "$extensions" ${
        lib.optionalString (exclude != [ ]) "-x ${lib.escapeShellArgs exclude}"
      }
      archiveRoot="$extensions/"${lib.escapeShellArg archiveDirectory}
      test -f "$archiveRoot/Module.manifest"
      tr -d '\r' < "$archiveRoot/extension.properties" | grep -Fxq ${lib.escapeShellArg "version=${ghidraVersion}"}
      extensionRoot="$extensions/"${lib.escapeShellArg finalAttrs.pname}
      if [ "$archiveRoot" != "$extensionRoot" ]; then
        mv "$archiveRoot" "$extensionRoot"
      fi
      touch "$extensionRoot/.dbDirLock"
      runHook postInstall
    '';
    inherit postInstall;

    passthru = sourcePackage.passthru // {
      inherit ghidra;
      # Keep the source pin updatable and available to ReVa's Python package
      inherit (sourcePackage) src;
      moduleRoot = "${finalAttrs.finalPackage}/lib/ghidra/Ghidra";
    };
    meta = sourcePackage.meta // {
      sourceProvenance = [ lib.sourceTypes.binaryBytecode ];
    };
  })
