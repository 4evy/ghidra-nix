{
  lib,
  stdenv,
  zlib,
  ghidraSource,
}:
stdenv.mkDerivation (finalAttrs: {
  pname = "ghidra-native";
  inherit (ghidraSource) version src;
  sourceRoot = "source/Ghidra/Features/Decompiler/src/decompile/cpp";
  outputs = [
    "out"
    "sleigh"
  ];
  buildInputs = [ zlib ];
  strictDeps = true;
  doCheck = false;
  doInstallCheck = false;
  enableParallelBuilding = true;
  # Upstream's Makefile assumes Linux x86 or Intel Darwin. Nix selects the
  # compiler and architecture, and system zlib replaces the bundled copy
  buildPhase = ''
    runHook preBuild
    make CXX="$CXX -std=c++11" ARCH_TYPE= ADDITIONAL_FLAGS= -j"$NIX_BUILD_CORES" ghidra_opt
    make CXX="$CXX -std=c++11" ARCH_TYPE= ADDITIONAL_FLAGS= -j"$NIX_BUILD_CORES" sleigh_opt
    runHook postBuild
  '';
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
    homepage = "https://github.com/NationalSecurityAgency/ghidra";
    license = lib.licenses.asl20;
    platforms = [
      "x86_64-linux"
      "aarch64-linux"
      "aarch64-darwin"
    ];
  };
})
