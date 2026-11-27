# Stable public one-shot, context, streaming, dictionary and error APIs only
# Custom allocator and sequence callbacks require STATIC_LINKING_ONLY and
# deliberately remain outside this shared-library ABI surface
{
  lib,
  callPackage,
  zstd,
}:
callPackage ../api/headers.nix {
  name = "zstd";
  headers = "${zstd.src}/lib";
  hosted = true;
  windowsConvention = "__cdecl";
  includes = [
    "zstd.h"
    "zstd_errors.h"
  ];
  functionPrefixes = [ "ZSTD_" ];
  typePrefixes = [ "ZSTD_" ];
  requiredFunctions = [
    "ZSTD_versionNumber"
    "ZSTD_versionString"
    "ZSTD_compress"
    "ZSTD_decompress"
    "ZSTD_compressBound"
    "ZSTD_getFrameContentSize"
    "ZSTD_findFrameCompressedSize"
    "ZSTD_isError"
    "ZSTD_getErrorCode"
    "ZSTD_getErrorName"
    "ZSTD_getErrorString"
    "ZSTD_createCCtx"
    "ZSTD_freeCCtx"
    "ZSTD_createDCtx"
    "ZSTD_freeDCtx"
    "ZSTD_compress2"
    "ZSTD_CCtx_setParameter"
    "ZSTD_CCtx_reset"
    "ZSTD_cParam_getBounds"
    "ZSTD_DCtx_setParameter"
    "ZSTD_DCtx_reset"
    "ZSTD_createCStream"
    "ZSTD_initCStream"
    "ZSTD_compressStream2"
    "ZSTD_endStream"
    "ZSTD_freeCStream"
    "ZSTD_createDStream"
    "ZSTD_initDStream"
    "ZSTD_decompressStream"
    "ZSTD_freeDStream"
    "ZSTD_compress_usingDict"
    "ZSTD_decompress_usingDict"
    "ZSTD_createCDict"
    "ZSTD_freeCDict"
    "ZSTD_createDDict"
    "ZSTD_freeDDict"
    "ZSTD_CCtx_refCDict"
    "ZSTD_DCtx_refDDict"
    "ZSTD_CCtx_loadDictionary"
    "ZSTD_DCtx_loadDictionary"
  ];
  requiredTypes = [
    "ZSTD_CCtx"
    "ZSTD_DCtx"
    "ZSTD_CStream"
    "ZSTD_DStream"
    "ZSTD_CDict"
    "ZSTD_DDict"
    "ZSTD_inBuffer"
    "ZSTD_outBuffer"
    "ZSTD_bounds"
    "ZSTD_strategy"
    "ZSTD_cParameter"
    "ZSTD_dParameter"
    "ZSTD_ResetDirective"
    "ZSTD_EndDirective"
    "ZSTD_ErrorCode"
  ];
  licenseFiles = [
    "${zstd.src}/LICENSE"
    "${zstd.src}/COPYING"
  ];
  homepage = "https://facebook.github.io/zstd/";
  license = with lib.licenses; [
    bsd3
    gpl2Only
  ];
}
