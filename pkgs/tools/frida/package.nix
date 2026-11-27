{
  lib,
  stdenv,
  buildPackages,
  callPackage,
  buildNpmPackage,
  fetchNpmDeps,
  fetchurl,
  nodejs_26,
  meson,
  ninja,
  pkg-config,
  python3,
  fridaCore ? callPackage ./core.nix { },
}:
let
  version = fridaCore.version;
  src =
    (fetchurl {
      name = "frida-${version}.tgz";
      url = "https://registry.npmjs.org/frida/-/frida-${version}.tgz";
      hash = "sha256-Xq6NkK2a2NPYI4KhlyOTZKwSmZZL25k/Tn+m5Z1IN0M=";
    }).overrideAttrs
      (old: {
        passthru = (old.passthru or { }) // {
          updateScript = fridaCore.updateScript;
        };
      });
  lockfile = "${fridaCore.src}/subprojects/frida-node/package-lock.json";
  postPatch = ''
    cp ${lockfile} package-lock.json
    chmod u+w package-lock.json
    substituteInPlace meson.build \
      --replace-fail "dependency('frida-core-1.0', default_options:" \
        "dependency('frida-core-1.0', static: true, default_options:"
    # Nested npm ci installs fresh, unpatched TypeScript launcher shebangs
    substituteInPlace src/tsc.py \
      --replace-fail '[npm, "exec", "tsc"]' \
        '[Path("${lib.meta.getExe buildPackages.nodejs_26}"), Path("node_modules/typescript/lib/tsc.js")]'
  '';
in
buildNpmPackage (finalAttrs: {
  pname = "frida-node";
  inherit version src postPatch;
  nodejs = nodejs_26;
  npmDeps =
    (fetchNpmDeps {
      name = "frida-node-npm-deps";
      inherit (finalAttrs) src postPatch;
      patches = finalAttrs.patches or [ ];
      dontConfigure = true;
      hash = "sha256-RH98imT4Kfhc2pNUNlDbzPeJ65u/OF07jO5PRcEfvZ8=";
    }).overrideAttrs
      (old: {
        passthru = (old.passthru or { }) // {
          updateScript = fridaCore.updateScript;
        };
      });
  npmRebuildFlags = [ "--ignore-scripts" ];
  nativeBuildInputs = [
    meson
    ninja
    pkg-config
    python3
  ];
  buildInputs = [ fridaCore ];
  dontUseMesonConfigure = true;
  env = {
    NODE_INCLUDE_PATH = "${nodejs_26}/include/node";
    npm_config_offline = "true";
  };
  configurePhase = ''
    runHook preConfigure
    cp ${./abi-bits.py} scripts/fetch-abi-bits.py
    # JITs use separate executable mappings, never an executable addon stack
    meson setup build --prefix="$out" --libdir=lib --buildtype=release \
      ${lib.strings.optionalString stdenv.hostPlatform.isLinux "-Dc_link_args=-Wl,-z,noexecstack"} \
      --wrap-mode=nodownload
    runHook postConfigure
  '';
  buildPhase = ''
    runHook preBuild
    ninja -C build -j"$NIX_BUILD_CORES"
    runHook postBuild
  '';
  installPhase = ''
    runHook preInstall
    ninja -C build install
    npm prune --omit=dev --ignore-scripts
    cp -r node_modules "$out/lib/node_modules/frida/"
    runHook postInstall
  '';
  passthru = {
    core = fridaCore;
    inherit lockfile;
    moduleDirectory = "${finalAttrs.finalPackage}/lib/node_modules/frida";
    updateScript = fridaCore.updateScript;
  };
  meta = {
    description = "Source-built Frida dynamic instrumentation Node.js bindings";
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
})
