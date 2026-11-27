{
  lib,
  runCommand,
  callPackage,
  fetchurl,
  fetchFromGitHub,
  pkgsCross,
  llvmPackages,
  python315,
  apple-sdk_14,
}:
let
  mingw = pkgsCross.mingw-msvcrt-x86_64.windows.mingw_w64_headers;
  windows = callPackage ./windows/headers.nix { inherit mingw; };
  xbox = callPackage ./xbox/headers.nix { };
  vulkan = callPackage ./vulkan/headers.nix { };
  graphics = callPackage ./opengl/headers.nix { };
  opencl = callPackage ./opencl/headers.nix { };
  sdl = callPackage ./sdl/headers.nix { };
  sqlite = callPackage ./sqlite/headers.nix { };
  curl = callPackage ./curl/headers.nix { };
  openssl3 = callPackage ./openssl/headers.nix { };
  zlib = callPackage ./zlib/headers.nix { };
  zstd = callPackage ./zstd/headers.nix { };
  # Pin the generator's last change, not unrelated ReScaleFrame commits
  generator = fetchurl {
    url = "https://raw.githubusercontent.com/KillerPixelCrew/ReScaleFrame/6e6cf04bb93dc51ff113de6904794f81aa7525ad/tools/ghidra/build-directx-types.py";
    hash = "sha256-DUv0bNw6TewlRt1aut3OeLYFLqzxJiAGb+1inMmkLwQ=";
  };
  cgs = fetchFromGitHub {
    owner = "NUIKit";
    repo = "CGSInternal";
    rev = "c4f6f559d624dc1cfc2bf24c8c19dbf653317fcf";
    hash = "sha256-OXwR8fpcdQxahGY8e5rQtFaPrHuNoXTwcmCRNu18ld8=";
  };
in
runCommand "ghidra-platform-headers"
  {
    nativeBuildInputs = [ llvmPackages.clang-unwrapped ];
    passthru = {
      inherit
        mingw
        generator
        cgs
        windows
        xbox
        vulkan
        opencl
        sqlite
        curl
        openssl3
        zlib
        zstd
        ;
      sdk = apple-sdk_14.src;
      inherit (graphics) opengl gles egl;
      inherit (sdl) sdl2 sdl3;
    };
    meta = {
      description = "Pinned platform, graphics, multimedia, networking, crypto, database, and compression declarations for Ghidra";
      license = mingw.meta.license ++ [
        lib.licenses.mit
        lib.licenses.zlib
        lib.licenses.cc0
        lib.licenses.asl20
        lib.licenses.curl
        lib.licenses.publicDomain
        lib.licenses.bsd3
      ];
      platforms = lib.platforms.unix;
    };
  }
  ''
    mkdir -p "$out/directx" "$out/cgs"
    ln -s ${windows} "$out/windows"
    ln -s ${xbox} "$out/xbox"
    ln -s ${vulkan} "$out/vulkan"
    ln -s ${graphics.opengl} "$out/opengl"
    ln -s ${graphics.gles} "$out/gles"
    ln -s ${graphics.egl} "$out/egl"
    ln -s ${opencl} "$out/opencl"
    ln -s ${sdl.sdl2} "$out/sdl2"
    ln -s ${sdl.sdl3} "$out/sdl3"
    ln -s ${sqlite} "$out/sqlite"
    ln -s ${curl} "$out/curl"
    ln -s ${openssl3} "$out/openssl3"
    ln -s ${zlib} "$out/zlib"
    ln -s ${zstd} "$out/zstd"
    ${python315.interpreter} ${generator} "$out/directx" --sysroot ${mingw}/include
    ${python315.interpreter} ${./frameworks.py} ${cgs} ${apple-sdk_14.src} "$out/cgs"
    cp ${mingw.src} "$out/mingw-source.tar.bz2"
  ''
