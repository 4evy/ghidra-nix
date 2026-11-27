# Standard cdecl zlib ABI, including gzip, checksums and inflateBack callbacks
# zconf.h.in is upstream configure's clean header before feature detection
# Target feature flags below select real sysroot off_t, never the build ABI
{
  lib,
  callPackage,
  runCommand,
  zlib,
}:
let
  headers = runCommand "ghidra-zlib-source-headers" { } ''
    tar -xf ${zlib.src}
    cd zlib-*
    mkdir -p "$out"
    cp zlib.h LICENSE "$out/"
    cp zconf.h.in "$out/zconf.h"
  '';
  unixFlags = [ "-DHAVE_UNISTD_H=1" ];
in
callPackage ../api/headers.nix {
  name = "zlib";
  inherit headers;
  hosted = true;
  windowsConvention = "__cdecl";
  includes = [ "zlib.h" ];
  functionPrefixes = [
    "deflate"
    "inflate"
    "compress"
    "uncompress"
    "adler32"
    "crc32"
    "gz"
    "zlib"
    "zError"
    "get_crc_table"
  ];
  typePrefixes = [
    "z_"
    "gz"
    "Byte"
    "uInt"
    "uLong"
    "charf"
    "intf"
    "voidp"
    "alloc_func"
    "free_func"
    "in_func"
    "out_func"
  ];
  requiredFunctions = [
    "zlibVersion"
    "zlibCompileFlags"
    "deflateInit_"
    "deflateInit2_"
    "deflate"
    "deflateEnd"
    "deflateSetHeader"
    "inflateInit_"
    "inflateInit2_"
    "inflate"
    "inflateEnd"
    "inflateGetHeader"
    "inflateBackInit_"
    "inflateBack"
    "inflateBackEnd"
    "compress2"
    "compressBound"
    "uncompress2"
    "adler32"
    "adler32_z"
    "adler32_combine"
    "crc32"
    "crc32_z"
    "crc32_combine"
    "get_crc_table"
    "gzopen"
    "gzdopen"
    "gzread"
    "gzwrite"
    "gzprintf"
    "gzseek"
    "gztell"
    "gzoffset"
    "gzclose"
    "zError"
  ];
  requiredTypes = [
    "z_stream"
    "z_streamp"
    "gz_header"
    "gz_headerp"
    "gzFile"
    "Bytef"
    "uInt"
    "uLong"
    "z_size_t"
    "z_crc_t"
    "alloc_func"
    "free_func"
    "in_func"
    "out_func"
  ];
  clangFlags = [ "-DHAVE_STDARG_H=1" ];
  clangFlagsByProfile = {
    linux-x86_64 = unixFlags ++ [ "-D_LARGEFILE64_SOURCE=1" ];
    linux-aarch64 = unixFlags ++ [ "-D_LARGEFILE64_SOURCE=1" ];
    macos-x86_64 = unixFlags;
    macos-aarch64 = unixFlags;
  };
  licenseFiles = [ "${headers}/LICENSE" ];
  homepage = "https://zlib.net/";
  license = lib.licenses.zlib;
}
