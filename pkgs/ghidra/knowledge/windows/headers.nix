# PopulatePlatformKnowledge.java windows loads this profile explicitly
# Auto selects it for x86/x86-64 PE programs instead of the stock VS2012 archive
# Coverage follows data/catalog.json's Windows 10 headers, including NT and XInput
{
  lib,
  runCommand,
  llvmPackages,
  python315,
  pkgsCross,
  mingw ? pkgsCross.mingw-msvcrt-x86_64.windows.mingw_w64_headers,
}:
runCommand "ghidra-windows-headers"
  {
    passthru = {
      inherit mingw;
      source = mingw.src;
    };
    meta = {
      description = "Compiler-derived Win32 and native NT declarations for Ghidra";
      inherit (mingw.meta) license;
      platforms = lib.platforms.unix;
    };
  }
  ''
    ${python315.interpreter} ${./.}/generate.py ${mingw}/include "$out" \
      --clang ${llvmPackages.clang-unwrapped}/bin/clang \
      --linker ${llvmPackages.lld}/bin/lld-link
  ''
