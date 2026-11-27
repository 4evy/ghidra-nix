# PopulatePlatformKnowledge.java xbox requires 32-bit x86 with a Windows ABI
# This profile is explicit only: Xbox NtCreateFile differs from Windows NT
# Original Xbox kernel only, not XAPI or Xbox 360/One/Series declarations
# Installed data/xbox contains the CC0 source, ordinal map, and provenance
{
  lib,
  runCommand,
  fetchFromGitHub,
  llvmPackages,
  python315,
}:
let
  provenance = (lib.trivial.importJSON ./data/catalog.json).provenance;
  nxdk = fetchFromGitHub {
    owner = "XboxDev";
    repo = "nxdk";
    rev = provenance.revision;
    hash = provenance.source_nar_hash;
  };
in
runCommand "ghidra-original-xbox-headers"
  {
    nativeBuildInputs = [
      llvmPackages.clang-unwrapped
      llvmPackages.lld
    ];
    passthru = {
      inherit nxdk;
      target = provenance.target;
      artifact = provenance.import_artifact;
      language = provenance.ghidra_language;
      compiler = provenance.ghidra_compiler;
    };
    meta = {
      description = "Original Xbox kernel DWARF types and ordinals from nxdk";
      homepage = "https://github.com/XboxDev/nxdk";
      # Only the CC0 kernel headers, ordinal map, and license are redistributed
      license = lib.licenses.cc0;
      platforms = lib.platforms.unix;
    };
  }
  ''
    ${python315.interpreter} ${./.}/generate.py ${nxdk} "$out" \
      --clang ${llvmPackages.clang-unwrapped}/bin/clang \
      --linker ${llvmPackages.lld}/bin/lld-link
  ''
