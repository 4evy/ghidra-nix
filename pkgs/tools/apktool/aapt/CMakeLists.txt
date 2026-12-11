cmake_minimum_required(VERSION 3.19)
project(aapt2 LANGUAGES C CXX)
set(CMAKE_C_STANDARD 11)
set(CMAKE_CXX_STANDARD 23)
set(SRC ${PROJECT_SOURCE_DIR}/src)
set(PROTOC_COMPILER "${PROTOC_PATH}")
add_compile_definitions(_FILE_OFFSET_BITS=64 _GNU_SOURCE)
if(APPLE)
  add_compile_definitions(_DARWIN_C_SOURCE)
endif()
find_package(Protobuf CONFIG REQUIRED)
find_package(fmt CONFIG REQUIRED)
find_package(ZLIB REQUIRED)
find_package(PNG REQUIRED)
find_package(EXPAT REQUIRED)
find_package(OpenSSL REQUIRED)
find_package(PkgConfig REQUIRED)
find_package(Threads REQUIRED)
pkg_check_modules(PCRE2 REQUIRED IMPORTED_TARGET libpcre2-8)
add_library(expat ALIAS EXPAT::EXPAT)
add_library(png_static ALIAS PNG::PNG)
add_library(crypto ALIAS OpenSSL::Crypto)
add_library(ssl ALIAS OpenSSL::SSL)
add_library(pcre2-8 ALIAS PkgConfig::PCRE2)
add_library(sdk_system_libs INTERFACE)
target_link_libraries(sdk_system_libs INTERFACE ZLIB::ZLIB Threads::Threads
                                                ${CMAKE_DL_LIBS})

# Reuse the matching AOSP source lists, without the unrelated SDK applications
foreach(
  component
  base
  log
  cutils
  utils
  androidfw
  ziparchive
  buildversion)
  include(lib/lib${component}.cmake)
endforeach()

# Match AOSP's host source selection instead of Android device-only services
set(log_sources
    log_event_list.cpp
    log_event_write.cpp
    logger_name.cpp
    logger_read.cpp
    logger_write.cpp
    logprint.cpp
    properties.cpp
    event_tag_map.cpp)
list(TRANSFORM log_sources PREPEND "${SRC}/logging/liblog/")
set_property(TARGET liblog PROPERTY SOURCES ${log_sources})
set(cutils_sources
    config_utils.cpp
    iosched_policy.cpp
    load_file.cpp
    native_handle.cpp
    properties.cpp
    record_stream.cpp
    strlcpy.c
    trace-host.cpp
    ashmem-host.cpp
    fs.cpp
    hashmap.cpp
    multiuser.cpp
    str_parms.cpp
    sockets.cpp
    socket_inaddr_any_server_unix.cpp
    socket_local_client_unix.cpp
    socket_local_server_unix.cpp
    socket_network_client_unix.cpp
    sockets_unix.cpp)
if(CMAKE_SYSTEM_NAME STREQUAL "Linux")
  list(APPEND cutils_sources canned_fs_config.cpp fs_config.cpp)
endif()
list(TRANSFORM cutils_sources PREPEND "${SRC}/core/libcutils/")
set_property(TARGET libcutils PROPERTY SOURCES ${cutils_sources})
get_target_property(utils_sources libutils SOURCES)
list(REMOVE_ITEM utils_sources "${SRC}/core/libutils/Trace.cpp")
if(NOT CMAKE_SYSTEM_NAME STREQUAL "Linux")
  list(REMOVE_ITEM utils_sources "${SRC}/core/libutils/Looper.cpp")
endif()
set_property(TARGET libutils PROPERTY SOURCES ${utils_sources})
get_target_property(base_sources libbase SOURCES)
list(REMOVE_ITEM base_sources "${SRC}/libbase/test_utils.cpp")
set_property(TARGET libbase PROPERTY SOURCES ${base_sources})

# Host resource mapping uses AOSP's ordinary mmap branch, not Android incfs
add_library(libincfs STATIC ${SRC}/incremental_delivery/incfs/util/map_ptr.cpp)
target_include_directories(
  libincfs
  PRIVATE ${SRC}/incremental_delivery/incfs/util/include ${SRC}/libbase/include
          ${SRC}/core/libutils/include ${SRC}/core/libcutils/include
          ${SRC}/logging/liblog/include)
include(cmake/protoc.cmake)
include(build-tools/aapt2.cmake)
get_target_property(aapt2_libraries aapt2 LINK_LIBRARIES)
list(REMOVE_ITEM aapt2_libraries libselinux libsepol libpackagelistparser)
set_property(TARGET aapt2 PROPERTY LINK_LIBRARIES ${aapt2_libraries})
