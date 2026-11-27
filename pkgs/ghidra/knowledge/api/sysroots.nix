{
  pkgsCross,
  apple-sdk_14,
}:
let
  mingw = pkgsCross.mingw-msvcrt-x86_64.windows.mingw_w64_headers;
  linuxX64 = pkgsCross.gnu64.glibc.dev;
  linuxArm64 = pkgsCross.aarch64-multiplatform.glibc.dev;
  windows = target: [
    "--target=${target}"
    "-nostdlibinc"
    "-fms-extensions"
    "-isystem"
    "${mingw}/include"
  ];
  linux = headers: [
    "-nostdlibinc"
    "-isystem"
    "${headers}/include"
    "-D_GNU_SOURCE=1"
  ];
  darwin = [
    "-nostdlibinc"
    "-isysroot"
    "${apple-sdk_14.src}"
    "-isystem"
    "${apple-sdk_14.src}/usr/include"
    "-iframework"
    "${apple-sdk_14.src}/System/Library/Frameworks"
  ];
in
{
  windows-x86 = windows "i686-w64-windows-gnu";
  windows-x86_64 = windows "x86_64-w64-windows-gnu";
  linux-x86_64 = linux linuxX64;
  linux-aarch64 = linux linuxArm64;
  macos-x86_64 = darwin;
  macos-aarch64 = darwin;
}
