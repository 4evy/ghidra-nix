{
  lib,
  stdenv,
  unzip,
  binutils-unwrapped-all-targets,
  ghidra,
}:
stdenv.mkDerivation (finalAttrs: {
  pname = "gnudisassembler";
  inherit (ghidra) version;
  src = ghidra.extensionArchive "GnuDisassembler";
  nativeBuildInputs = [ unzip ];
  buildInputs = [ binutils-unwrapped-all-targets ];
  strictDeps = true;
  dontConfigure = true;
  # The extension includes ELF stubs used as data, not executables
  dontPatchELF = true;
  dontStrip = true;
  postPatch = ''
    substituteInPlace src/gdis/c/disasm_1.c --replace-fail '#include "config.h"' ""
  '';
  buildPhase = ''
    runHook preBuild
    mkdir -p build/os/${ghidra.platform}
    # bfd.h requires PACKAGE to identify the including application
    "$CC" -O2 -std=gnu17 -DPACKAGE=\"gdis\" src/gdis/c/disasm_1.c \
      -lopcodes -lbfd -o build/os/${ghidra.platform}/gdis
    runHook postBuild
  '';
  installPhase = ''
    runHook preInstall
    root="$out/lib/ghidra/Ghidra/Extensions/GnuDisassembler"
    mkdir -p "$root"
    cp -r . "$root"
    touch "$root/.dbDirLock"
    runHook postInstall
  '';
  passthru = {
    inherit ghidra;
    inherit (ghidra) updateScript;
    moduleRoot = "${finalAttrs.finalPackage}/lib/ghidra/Ghidra";
  };
  meta = {
    description = "GNU multi-architecture disassembler for Ghidra";
    inherit (ghidra.meta) homepage;
    license = lib.licenses.gpl3Plus;
    platforms = lib.platforms.linux;
  };
})
