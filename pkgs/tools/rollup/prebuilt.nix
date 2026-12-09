{
  lib,
  stdenv,
  stdenvNoCC,
  autoPatchelfHook,
  fetchurl,
}:
{
  npmScope,
  npmPackage,
  npmFileBase ? npmPackage,
  buildFromSource,
}:
attrs:
let
  inherit (stdenv) hostPlatform;
  suffix =
    {
      x86_64-linux = "linux-x64-gnu";
      aarch64-linux = "linux-arm64-gnu";
      x86_64-darwin = "darwin-x64";
      aarch64-darwin = "darwin-arm64";
    }
    .${hostPlatform.system} or null;
  useRelease = suffix != null && (!hostPlatform.isLinux || hostPlatform.isGnu);
in
if !useRelease then
  buildFromSource attrs
else
  stdenvNoCC.mkDerivation (
    finalAttrs:
    let
      sourceAttrs = attrs finalAttrs;
      archiveName = "${npmPackage}-${suffix}";
      # Keep the source derivation available for refreshing its vendor hash
      fromSource = buildFromSource (
        sourceAttrs
        // {
          inherit (finalAttrs) version src cargoHash;
          passthru = removeAttrs (sourceAttrs.passthru or { }) [ "updateScript" ];
        }
      );
    in
    sourceAttrs
    // {
      nativeBuildInputs = lib.optional hostPlatform.isLinux autoPatchelfHook;
      buildInputs = lib.optional hostPlatform.isLinux (lib.getLib stdenv.cc.cc);
      npmArchive = fetchurl {
        url = "https://registry.npmjs.org/${npmScope}/${archiveName}/-/${archiveName}-${finalAttrs.version}.tgz";
        hash = finalAttrs.passthru.npmHashes.${suffix};
      };
      dontConfigure = true;
      dontBuild = true;
      dontStrip = true;
      installPhase = ''
        runHook preInstall
        mkdir -p "$out/lib"
        tar -xOf "$npmArchive" package/${npmFileBase}.${suffix}.node \
          > "$out/lib/${finalAttrs.nodeAddonName}.node"
        runHook postInstall
      '';
      passthru = (sourceAttrs.passthru or { }) // {
        inherit fromSource;
        inherit (finalAttrs) cargoPackage nodeAddonName;
        inherit (fromSource) cargoDeps;
        binding = "${finalAttrs.finalPackage}/lib/${finalAttrs.nodeAddonName}.node";
      };
      meta = sourceAttrs.meta // {
        sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
      };
    }
  )
