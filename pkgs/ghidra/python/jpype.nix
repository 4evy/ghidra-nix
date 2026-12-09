{
  lib,
  stdenv,
  python3Packages,
  fetchPypi,
  autoPatchelfHook,
  jdk25,
  callPackage,
}:
let
  inherit (stdenv) hostPlatform;
  inherit (python3Packages) python;
  version = "1.8.1";
  cp = "cp${lib.replaceStrings [ "." ] [ "" ] python.pythonVersion}";
  platforms = {
    aarch64-darwin = {
      platform = "macosx_11_0_universal2";
      cp314 = "55373f7998f7ad3644ec1545bd15bf1bcf31ac07909e104328f7511da2d5f2cc";
      cp315 = "3e869185ed9cb2f55526f1007ce54bb21dbb85a83448d5273ecb224fa01feedd";
    };
    aarch64-linux = {
      platform = "manylinux_2_24_aarch64.manylinux_2_28_aarch64";
      cp314 = "93689a7ebc0df8a61db30b8d42a91e4d2c8fa90e08fef0c072efc81e79ceeab0";
      cp315 = "fb255e889bf1269c30861e9aeaa57c9ba2e733ba9ad26a06e2ba905c7eaa52ca";
    };
    x86_64-linux = {
      platform = "manylinux_2_24_x86_64.manylinux_2_28_x86_64";
      cp314 = "5fd3eff757e30d8060ffa83ccae48cdcd134cca7ddb907db574a3539d1de3953";
      cp315 = "72cbd71fd1f6f090445589808787cd1ac043cba1513ddba41f2102c7970495de";
    };
  };
  release = platforms.${hostPlatform.system};
in
python3Packages.buildPythonPackage (finalAttrs: {
  pname = "jpype1";
  inherit version;
  format = "wheel";
  src = fetchPypi {
    inherit (finalAttrs) pname version;
    format = "wheel";
    inherit (release) platform;
    dist = cp;
    python = cp;
    abi = cp;
    sha256 = release.${cp};
  };
  nativeBuildInputs = lib.optional hostPlatform.isLinux autoPatchelfHook;
  buildInputs = lib.optional hostPlatform.isLinux (lib.getLib stdenv.cc.cc);
  dependencies = [ python3Packages.packaging ];
  dontStrip = true;
  doCheck = false;
  passthru = {
    jdk = jdk25;
    updateScript = callPackage ./update-jpype.nix { };
  };
  meta = {
    description = "Python to Java bridge, from the official platform wheel";
    homepage = "https://jpype.readthedocs.io/";
    license = lib.licenses.asl20;
    platforms = builtins.attrNames platforms;
    sourceProvenance = with lib.sourceTypes; [
      binaryNativeCode
      binaryBytecode
    ];
  };
})
