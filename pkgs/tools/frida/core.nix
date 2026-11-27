{
  lib,
  stdenv,
  buildPackages,
  gccMultiStdenv,
  callPackage,
  darwin,
  ninja,
  pkg-config,
  nodejs_26,
  go_1_26,
  flex,
  bison,
  gettext,
  gperf,
  perl,
}:
let
  # Frida's native compatibility build probes CC -m32 for its x86 agent
  buildStdenv =
    if stdenv.hostPlatform.isLinux && stdenv.hostPlatform.isx86_64 then gccMultiStdenv else stdenv;
  defaultSrc = callPackage ./source.nix { };
in
buildStdenv.mkDerivation (
  finalAttrs:
  let
    deps = callPackage ./dependencies.nix {
      inherit (finalAttrs) src version;
      updateScript = finalAttrs.src.updateScript or defaultSrc.updateScript;
    };
    tools = buildPackages.callPackage ./build/tools.nix { inherit deps; };
    inherit (tools)
      buildPython
      nativeFile
      nestedNinja
      npm
      ;
    librarySources = lib.attrsets.filterAttrs (
      name: source:
      !(builtins.elem name [
        "vala"
        "gvdb"
        "publicsuffix"
      ])
      && lib.attrsets.isDerivation source
    ) deps.sources;
    sourceSetup = callPackage ./build/source.nix { inherit deps librarySources; };
    patches = callPackage ./build/patch.nix {
      inherit deps buildPython librarySources;
      inherit (buildPackages) darwin rcodesign;
    };
  in
  {
    pname = "frida-core";
    version = finalAttrs.src.version or defaultSrc.version;
    src = defaultSrc;

    nativeBuildInputs = [
      deps.meson
      ninja
      pkg-config
      buildPython
      deps.vala
      npm
      nodejs_26
      go_1_26
      flex
      bison
      gettext
      gperf
      perl
    ]
    ++ lib.lists.optionals stdenv.hostPlatform.isDarwin [
      darwin.cctools
      buildPackages.rcodesign
      buildPackages.swiftPackages.swiftc
    ];
    env = {
      FRIDA_VERSION = finalAttrs.version;
      FRIDA_ALLOWED_PREBUILDS = "";
      NINJA = lib.meta.getExe nestedNinja;
    }
    // lib.attrsets.optionalAttrs stdenv.hostPlatform.isLinux {
      # Generated assembly, including OpenSSL's, omits GNU-stack notes
      NIX_CFLAGS_COMPILE = "-Wa,--noexecstack";
      # Injected agents cannot rely on the target loading the C++ runtime
      NIX_CFLAGS_LINK = "-static-libgcc -static-libstdc++";
    }
    // lib.attrsets.optionalAttrs stdenv.hostPlatform.isDarwin {
      SWIFTC = lib.meta.getExe' buildPackages.swiftPackages.swiftc "swiftc";
    };
    inherit (sourceSetup) postUnpack;
    inherit (patches) patches postPatch;

    preConfigure = ''
      export HOME="$TMPDIR/home"
      mkdir -p "$HOME"
      export GOCACHE="$TMPDIR/go-cache"
      export GOPATH="$TMPDIR/go"
      export GOPROXY="file://${deps.goModules}"
      export GOSUMDB=off
      export GOMAXPROCS="$NIX_BUILD_CORES"
      export GOTOOLCHAIN=local
      export ESBUILD_BINARY_PATH=${lib.meta.getExe' deps.esbuild "esbuild"}
      # Releng finds native Vala through this prefix, not through PATH
      export FRIDA_DEPS="$TMPDIR/frida-deps"
      mkdir -p "$FRIDA_DEPS"
      toolchain_prefix="$(${lib.meta.getExe' buildPython "python3"} - <<'PY'
      import os
      from pathlib import Path
      from releng.deps import query_toolchain_prefix
      from releng.machine_spec import MachineSpec
      print(query_toolchain_prefix(MachineSpec.make_from_local_system(),
                                   Path(os.environ["FRIDA_DEPS"])))
      PY
      )"
      ln -s ${deps.vala} "$toolchain_prefix"
    '';

    # Fortified stdio bypasses Frida's private FILE implementation
    hardeningDisable = lib.lists.optionals stdenv.hostPlatform.isLinux [
      "fortify"
      "fortify3"
    ];

    doCheck = false;
    # Strip in Frida's postprocessor, before signing, not again during fixup
    dontStrip = stdenv.hostPlatform.isDarwin;
    mesonBuildType = "release";
    mesonWrapMode = "forcefallback";
    mesonAutoFeatures = "auto";
    mesonFlags = [
      "--native-file=${nativeFile}"
      "-Ddefault_library=static"
      "-Dfrida_python=disabled"
      "-Dfrida_tools=disabled"
      "-Dgadget=enabled"
      "-Dserver=enabled"
      "-Dportal=enabled"
      "-Dinject=enabled"
      "-Dfrida-core:compiler_backend=enabled"
      "-Dfrida-gum:v8=enabled"
      "-Dfrida-core:tests=disabled"
      "-Dfrida-gum:tests=disabled"
      "-Defni:tests=disabled"
      "-Didun:tests=disabled"
      "-Didun:examples=disabled"
      "-Didun:gstreamer=disabled"
      "-Dglib:tests=false"
      "-Dglib:installed_tests=false"
      "-Dglib-networking:tests=false"
      "-Dglib-networking:installed_tests=false"
      "-Djson-glib:tests=false"
      "-Djson-glib:installed_tests=false"
      "-Dlibsoup:tests=false"
      "-Dlibsoup:installed-tests=false"
      "-Dlibsoup:pkcs11_tests=disabled"
      "-Dlibffi:tests=false"
      "-Dlibgee:tests=disabled"
      "-Dlibnice:tests=disabled"
      "-Dlibnice:examples=disabled"
      "-Dlibusb:tests=disabled"
      "-Dlibusb:examples=disabled"
      "-Dlibpsl:tests=false"
      "-Dpcre2:test=false"
      "-Dusrsctp:sctp_build_programs=false"
    ]
    ++ lib.lists.optional stdenv.hostPlatform.isDarwin "-Dstrip=true";

    passthru = {
      inherit deps librarySources tools;
      inherit (deps) sources goModules updateScript;
    };
    meta = {
      description = "Frida instrumentation core and engines built from source";
      homepage = "https://frida.re";
      license = with lib.licenses; [
        lgpl2Plus
        wxWindowsException31
      ];
      platforms = [
        "x86_64-linux"
        "aarch64-linux"
        "aarch64-darwin"
      ];
    };
  }
)
