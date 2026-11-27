# The pinned libcurl public headers include easy/multi/share, MIME, URL,
# header/option introspection, WebSocket and deprecated form APIs
# system.h selects curl_off_t and socket types from the target compiler and SDK
{
  lib,
  callPackage,
  runCommand,
  curl,
}:
let
  headers = runCommand "ghidra-curl-source-headers-${curl.version}" { } ''
    mkdir source
    tar -xf ${curl.src} --strip-components=1 -C source
    mkdir -p "$out"
    cp -r source/include/curl "$out/"
    cp source/COPYING "$out/"
  '';
in
callPackage ../api/headers.nix {
  name = "curl";
  inherit headers;
  includes = [ "curl/curl.h" ];
  functionPrefixes = [ "curl_" ];
  typePrefixes = [
    "curl"
    "CURL"
  ];
  requiredFunctions = [
    "curl_global_init"
    "curl_global_init_mem"
    "curl_version_info"
    "curl_easy_init"
    "curl_easy_setopt"
    "curl_easy_getinfo"
    "curl_easy_perform"
    "curl_easy_cleanup"
    "curl_easy_send"
    "curl_easy_recv"
    "curl_multi_init"
    "curl_multi_setopt"
    "curl_multi_add_handle"
    "curl_multi_socket_action"
    "curl_multi_poll"
    "curl_multi_info_read"
    "curl_multi_cleanup"
    "curl_share_init"
    "curl_share_setopt"
    "curl_share_cleanup"
    "curl_url"
    "curl_url_get"
    "curl_url_set"
    "curl_url_cleanup"
    "curl_mime_init"
    "curl_mime_data_cb"
    "curl_slist_append"
    "curl_slist_free_all"
    "curl_easy_header"
    "curl_easy_option_by_name"
    "curl_ws_recv"
    "curl_ws_send"
    "curl_formadd"
    "curl_mprintf"
  ];
  requiredTypes = [
    "CURL"
    "CURLM"
    "CURLSH"
    "CURLU"
    "CURLcode"
    "CURLMcode"
    "CURLSHcode"
    "CURLUcode"
    "CURLoption"
    "CURLINFO"
    "CURLMsg"
    "curl_off_t"
    "curl_socket_t"
    "curl_socklen_t"
    "curl_write_callback"
    "curl_read_callback"
    "curl_xferinfo_callback"
    "curl_seek_callback"
    "curl_opensocket_callback"
    "curl_socket_callback"
    "curl_multi_timer_callback"
    "curl_lock_function"
    "curl_unlock_function"
    "curl_ssl_ctx_callback"
    "curl_mime"
    "curl_mimepart"
    "curl_version_info_data"
    "curl_blob"
    "curl_slist"
    "curl_sockaddr"
    "curl_waitfd"
    "curl_httppost"
    "curl_header"
    "curl_easyoption"
    "curl_ws_frame"
  ];
  hosted = true;
  windowsConvention = "__cdecl";
  # Disable only compiler-side argument-checking helpers, not deprecated APIs
  clangFlags = [
    "-DCURL_DISABLE_TYPECHECK"
    "-DCURL_STATICLIB"
  ];
  licenseFiles = [ "${headers}/COPYING" ];
  homepage = "https://curl.se/libcurl/";
  license = lib.licenses.curl;
}
