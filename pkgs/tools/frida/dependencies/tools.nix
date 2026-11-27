{
  lib,
  stdenv,
  buildPackages,
  darwin,
  libcxx,
  fetchFromGitHub,
  esbuild,
  src,
  sources,
  updateScript,
}:
let
  inherit (buildPackages)
    meson
    ninja
    pkg-config
    vala
    glib
    flex
    bison
    python3
    ;
  isNative = stdenv.buildPlatform == stdenv.hostPlatform;
  toolStdenv = if isNative then stdenv else buildPackages.stdenv;
  esbuildBase = if isNative then esbuild else buildPackages.esbuild;
in
{
  # Compatibility builds unpickle root metadata with this vendored Meson
  meson = meson.overridePythonAttrs (old: {
    pname = "frida-meson";
    version = "1.12.99";
    src = "${src}/releng/meson";
    patches = old.patches ++ [
      ../meson/machine-summaries.patch
      ../meson/machine-paths.patch
    ];
    doCheck = false;
    doInstallCheck = false;
    passthru = (old.passthru or { }) // {
      inherit updateScript;
      source = src;
    };
  });

  vala = toolStdenv.mkDerivation {
    pname = "frida-vala";
    version = "0.58.0-frida";
    src = sources.vala;
    nativeBuildInputs = [
      meson
      ninja
      pkg-config
      vala
      flex
      bison
      python3
    ];
    buildInputs = [ glib ];
    doCheck = false;
    # The compiler links to codegen, which upstream installs outside lib
    postFixup = lib.strings.optionalString toolStdenv.hostPlatform.isLinux ''
      patchelf --add-rpath "$out/lib/vala-0.58" "$out/bin/valac-0.58"
    '';
    passthru = {
      source = sources.vala;
      inherit updateScript;
    };
    meta.license = lib.licenses.lgpl21Plus;
  };

  # The SDK omits resolver headers and stubs, and native Nix libraries are arm64
  libresolvArm64e = darwin.libresolv.overrideAttrs (old: {
    pname = "frida-libresolv-arm64e";
    env = old.env // {
      NIX_CFLAGS_COMPILE = old.env.NIX_CFLAGS_COMPILE + " -arch arm64e";
    };
    mesonFlags = (old.mesonFlags or [ ]) ++ [ "-Ddefault_library=static" ];
    passthru = (old.passthru or { }) // {
      sourcePackage = darwin.libresolv;
      inherit updateScript;
    };
  });

  libcxxArm64e = (libcxx.override { enableShared = false; }).overrideAttrs (old: {
    pname = "frida-libcxx-arm64e";
    env = (old.env or { }) // {
      NIX_CFLAGS_COMPILE = (old.env.NIX_CFLAGS_COMPILE or "") + " -arch arm64e";
    };
    cmakeFlags = old.cmakeFlags ++ [ "-DCMAKE_OSX_ARCHITECTURES=arm64e" ];
    passthru = (old.passthru or { }) // {
      sourcePackage = libcxx;
      inherit updateScript;
    };
  });

  esbuild = esbuildBase.overrideAttrs (old: {
    pname = "frida-esbuild";
    version = "0.25.5";
    src =
      (fetchFromGitHub {
        owner = "evanw";
        repo = "esbuild";
        tag = "v0.25.5";
        sha256 = "0g2cpwbz8lk69rcknah398xigjnwx71fbjcwz5v5qdx68mk8dscd";
      }).overrideAttrs
        (oldSource: {
          passthru = (oldSource.passthru or { }) // {
            inherit updateScript;
          };
        });
    vendorHash = "sha256-+BfxCyg0KkDQpHt/wycy/8CTG6YBA/VJvJFhhzUnSiQ=";
    doCheck = false;
    passthru = (old.passthru or { }) // {
      inherit updateScript;
    };
    # Preserve the internal helper's derivation identity for SDK consumers
    meta = removeAttrs old.meta [ "mainProgram" ] // {
      changelog = "https://github.com/evanw/esbuild/blob/v0.25.5/CHANGELOG.md";
    };
  });
}
