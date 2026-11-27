{
  lib,
  callPackage,
  cmake,
  runCommand,
  writeText,
  SDL2,
  sdl3,
}:
let
  # Nixpkgs SDL2 is sdl2-compat, whose public headers retain the SDL2 ABI
  # Generate its Unix config with upstream's template, not host feature probes
  sdl2Config = writeText "ghidra-sdl2-configure.cmake" ''
    set(SDL2COMPAT_DISABLE_X11 ON)
    configure_file(
      "${SDL2.src}/include/SDL2/SDL_config_unix.h.cmake"
      "$ENV{out}/include/SDL2/SDL_config_unix.h"
    )
  '';
  sdl2Headers =
    runCommand "ghidra-sdl2-public-headers-${SDL2.version}"
      {
        nativeBuildInputs = [ cmake ];
        passthru.source = SDL2.src;
      }
      ''
        mkdir -p "$out/include"
        cp -r ${SDL2.src}/include/SDL2 "$out/include/SDL2"
        chmod -R u+w "$out/include/SDL2"
        cmake -P ${sdl2Config}
      '';
  typePrefixes = [
    "SDL_"
    "Uint"
    "Sint"
  ];
  commonFunctions = [
    "SDL_Init"
    "SDL_CreateWindow"
    "SDL_CreateRenderer"
    "SDL_RenderPresent"
    "SDL_PollEvent"
    "SDL_AddEventWatch"
    "SDL_OpenAudioDevice"
    "SDL_AddTimer"
    "SDL_GetKeyboardState"
    "SDL_GetMouseState"
    "SDL_LockMutex"
  ];
  commonTypes = [
    "SDL_Window"
    "SDL_Renderer"
    "SDL_Event"
    "SDL_EventFilter"
    "SDL_AudioSpec"
    "SDL_ThreadFunction"
    "SDL_TimerCallback"
    "SDL_LogOutputFunction"
    "SDL_HintCallback"
    "Uint64"
    "Sint64"
  ];
in
{
  # SDL.h includes the core APIs but not native SDL_syswm implementation structs
  # Upstream selects Windows/macOS configs and pointer widths for each target
  sdl2 = callPackage ../api/headers.nix {
    name = "sdl2";
    headers = "${sdl2Headers}/include";
    includes = [ "SDL2/SDL.h" ];
    hosted = true;
    windowsConvention = "__cdecl";
    functionPrefixes = [ "SDL_" ];
    typePrefixes = typePrefixes ++ [ "pfnSDL_" ];
    requiredFunctions = commonFunctions ++ [
      "SDL_LogSetOutputFunction"
      "SDL_CreateThread"
      "SDL_CreateThreadWithStackSize"
      "SDL_GameControllerOpen"
      "SDL_RWFromFile"
      "SDL_AllocRW"
      "SDL_OpenAudio"
    ];
    requiredTypes = commonTypes ++ [
      "SDL_bool"
      "SDL_GameController"
      "SDL_AudioCallback"
      "SDL_RWops"
    ];
    clangFlags = [ "-DSDL_MAIN_HANDLED=1" ];
    # SDL_main is implemented by the application, not an exported SDL entry
    excludedFunctions = [ "SDL_main" ];
    licenseFiles = [ "${SDL2.src}/LICENSE.txt" ];
    homepage = "https://github.com/libsdl-org/sdl2-compat";
    license = lib.licenses.zlib;
  };

  # SDL3's installed public headers are self-contained and need no build config
  # Keep the real Runtime thread entries rather than documentation-only macros
  sdl3 = callPackage ../api/headers.nix {
    name = "sdl3";
    headers = "${sdl3.src}/include";
    includes = [ "SDL3/SDL.h" ];
    hosted = true;
    windowsConvention = "__cdecl";
    functionPrefixes = [ "SDL_" ];
    inherit typePrefixes;
    requiredFunctions = commonFunctions ++ [
      "SDL_SetLogOutputFunction"
      "SDL_CreateThreadRuntime"
      "SDL_CreateThreadWithPropertiesRuntime"
      "SDL_OpenGamepad"
      "SDL_IOFromFile"
      "SDL_OpenIO"
      "SDL_OpenAudioDeviceStream"
      "SDL_SetAudioStreamGetCallback"
    ];
    requiredTypes = commonTypes ++ [
      "SDL_Gamepad"
      "SDL_AudioStreamCallback"
      "SDL_IOStream"
      "SDL_IOStreamInterface"
    ];
    # Disable SDL2 name-remapping diagnostics in this SDL3-only archive
    clangFlags = [ "-DSDL_DISABLE_OLD_NAMES=1" ];
    licenseFiles = [ "${sdl3.src}/LICENSE.txt" ];
    homepage = "https://libsdl.org/";
    license = lib.licenses.zlib;
  };
}
