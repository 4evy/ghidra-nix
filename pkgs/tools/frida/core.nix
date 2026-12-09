{
  lib,
  stdenvNoCC,
  fetchurl,
}:
let
  release = import ./source.nix;
  asset = release.platforms.${stdenvNoCC.hostPlatform.system}.core;
in
stdenvNoCC.mkDerivation (finalAttrs: {
  pname = "frida-core";
  inherit (release) version;
  src = fetchurl {
    url = "https://github.com/frida/frida/releases/download/${finalAttrs.version}/frida-core-devkit-${finalAttrs.version}-${asset.target}.tar.xz";
    inherit (asset) hash;
  };

  sourceRoot = ".";
  dontBuild = true;
  dontStrip = true;
  installPhase = ''
    runHook preInstall
    install -Dm644 frida-core.h "$out/include/frida-core.h"
    install -Dm644 libfrida-core.a "$out/lib/libfrida-core.a"
    install -Dm644 frida-core.gir "$out/share/gir-1.0/Frida-1.0.gir"
    runHook postInstall
  '';

  meta = {
    description = "Official prebuilt Frida Core C development kit";
    homepage = "https://frida.re";
    license = [
      lib.licenses.lgpl2Plus
      lib.licenses.wxWindowsException31
    ];
    platforms = builtins.attrNames release.platforms;
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
  };
})
