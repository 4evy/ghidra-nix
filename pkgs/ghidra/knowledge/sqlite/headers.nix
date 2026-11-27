# Core SQLite APIs, virtual tables, VFS callbacks and loadable-extension dispatch
# Keep sqlite3ext.h in core mode so its macros do not replace exported API names
{
  lib,
  callPackage,
  runCommand,
  buildPackages,
  sqlite,
  tcl,
  unzip,
}:
let
  headers =
    runCommand "ghidra-sqlite-source-headers"
      {
        nativeBuildInputs = [
          buildPackages.stdenv.cc
          tcl
          unzip
        ];
      }
      ''
        unzip -q ${sqlite.src}
        cd sqlite-src-*
        mkdir -p "$out"
        $CC -o mksourceid tool/mksourceid.c
        tclsh tool/mksqlite3h.tcl . -o "$out/sqlite3.h"
        cp src/sqlite3ext.h LICENSE.md "$out/"
      '';
in
callPackage ../api/headers.nix {
  name = "sqlite";
  inherit headers;
  hosted = true;
  windowsConvention = "__cdecl";
  includes = [
    "sqlite3.h"
    "sqlite3ext.h"
  ];
  functionPrefixes = [ "sqlite3_" ];
  typePrefixes = [
    "sqlite"
    "fts5"
    "Fts5"
  ];
  requiredFunctions = [
    "sqlite3_open_v2"
    "sqlite3_close_v2"
    "sqlite3_prepare_v3"
    "sqlite3_step"
    "sqlite3_reset"
    "sqlite3_finalize"
    "sqlite3_bind_blob64"
    "sqlite3_bind_text64"
    "sqlite3_bind_int64"
    "sqlite3_column_int64"
    "sqlite3_exec"
    "sqlite3_create_function_v2"
    "sqlite3_create_window_function"
    "sqlite3_create_collation_v2"
    "sqlite3_busy_handler"
    "sqlite3_set_authorizer"
    "sqlite3_progress_handler"
    "sqlite3_trace_v2"
    "sqlite3_update_hook"
    "sqlite3_commit_hook"
    "sqlite3_rollback_hook"
    "sqlite3_create_module_v2"
    "sqlite3_vfs_register"
    "sqlite3_vfs_find"
    "sqlite3_load_extension"
    "sqlite3_auto_extension"
    "sqlite3_enable_load_extension"
    "sqlite3_backup_init"
    "sqlite3_blob_open"
  ];
  requiredTypes = [
    "sqlite3"
    "sqlite3_stmt"
    "sqlite3_context"
    "sqlite3_value"
    "sqlite3_int64"
    "sqlite3_uint64"
    "sqlite3_destructor_type"
    "sqlite3_callback"
    "sqlite3_file"
    "sqlite3_io_methods"
    "sqlite3_vfs"
    "sqlite3_syscall_ptr"
    "sqlite3_mem_methods"
    "sqlite3_module"
    "sqlite3_vtab"
    "sqlite3_vtab_cursor"
    "sqlite3_index_info"
    "sqlite3_api_routines"
  ];
  clangFlags = [ "-DSQLITE_CORE" ];
  licenseFiles = [ "${headers}/LICENSE.md" ];
  homepage = "https://sqlite.org/";
  license = lib.licenses.publicDomain;
}
