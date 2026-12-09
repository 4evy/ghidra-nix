{
  lib,
  stdenv,
  stdenvNoCC,
  autoPatchelfHook,
  unzip,
  zlib,
  ghidraSource,
}:
let
  prebuilt = stdenv.hostPlatform.system == "x86_64-linux";
  builder = if prebuilt then stdenvNoCC else stdenv;
  releaseTools = "${ghidraSource.distroDirectory}/Ghidra/Features/Decompiler/os/linux_x86_64";
in
builder.mkDerivation (
  finalAttrs:
  {
    pname = "ghidra-native";
    inherit (ghidraSource) version;
    src = if prebuilt then ghidraSource.release else ghidraSource.src;
    outputs = [
      "out"
      "sleigh"
    ];
    strictDeps = true;
    installPhase = ''
      runHook preInstall
      install -Dm755 ghidra_opt "$out/bin/decompile"
      install -Dm755 sleigh_opt "$sleigh/bin/sleigh"
      runHook postInstall
    '';
    passthru = {
      inherit ghidraSource zlib;
      inherit (ghidraSource) updateScript;
      decompiler = "${finalAttrs.finalPackage}/bin/decompile";
      sleighCompiler = "${finalAttrs.finalPackage.sleigh}/bin/sleigh";
    };
    meta = {
      description = "Ghidra native decompiler and standalone Sleigh compiler";
      homepage = "https://ghidra-sre.org/";
      license = lib.licenses.asl20;
      sourceProvenance = with lib.sourceTypes; [ (if prebuilt then binaryNativeCode else fromSource) ];
      platforms = [
        "x86_64-linux"
        "aarch64-linux"
        "aarch64-darwin"
      ];
    };
  }
  // lib.optionalAttrs prebuilt {
    nativeBuildInputs = [
      unzip
      autoPatchelfHook
    ];
    buildInputs = [ (lib.getLib stdenv.cc.cc) ];
    dontUnpack = true;
    dontStrip = true;
    buildPhase = ''
      runHook preBuild
      unzip -p "$src" ${releaseTools}/decompile > ghidra_opt
      unzip -p "$src" ${releaseTools}/sleigh > sleigh_opt
      runHook postBuild
    '';
  }
  // lib.optionalAttrs (!prebuilt) {
    buildInputs = [ zlib ];
    sourceRoot = "source/Ghidra/Features/Decompiler/src/decompile/cpp";
    enableParallelBuilding = true;
    # Nix selects the host compiler and architecture, and provides system zlib
    buildPhase = ''
      runHook preBuild
      make CXX="$CXX -std=c++11" ARCH_TYPE= ADDITIONAL_FLAGS= -j"$NIX_BUILD_CORES" ghidra_opt
      make CXX="$CXX -std=c++11" ARCH_TYPE= ADDITIONAL_FLAGS= -j"$NIX_BUILD_CORES" sleigh_opt
      runHook postBuild
    '';
  }
)
