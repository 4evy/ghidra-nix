{
  lib,
  stdenv,
  fetchurl,
  nodejs_26,
  callPackage,
}:
let
  revision = "efbf8ebbe7b09351548fa0a4ed07b36c5d2e539b";
  addonApiVersion = "7.1.1";
  addonApi = fetchurl {
    url = "https://codeload.github.com/nodejs/node-addon-api/tar.gz/refs/tags/v${addonApiVersion}";
    hash = "sha256-IARmPvvBHHud6TodDC+qr/Q+LVMyfMCo/G4gisD5tfs=";
  };
in
stdenv.mkDerivation (finalAttrs: {
  pname = "node-pty-native";
  version = "1.1.0";
  # The updater follows @lydell/node-pty's documented Microsoft source revision
  src = fetchurl {
    name = "node-pty-source.tar.gz";
    url = "https://codeload.github.com/microsoft/node-pty/tar.gz/${revision}";
    hash = "sha256-rQ1JN6ztIp9O9TraJW1faNjGv6BQJeF7Ul9SlP1VcKE=";
  };
  nativeBuildInputs = [ nodejs_26 ];
  dontConfigure = true;
  buildPhase = ''
    runHook preBuild
    mkdir addon-api
    tar xf ${addonApi} -C addon-api --strip-components=1
    $CXX -shared -fPIC -std=c++17 -DNAPI_VERSION=8 \
      -DNODE_ADDON_API_CPP_EXCEPTIONS -DBUILDING_NODE_EXTENSION \
      -DNODE_GYP_MODULE_NAME=pty \
      -I${nodejs_26}/include/node -Iaddon-api \
      src/unix/pty.cc -o pty.node \
      ${
        lib.strings.optionalString (stdenv.hostPlatform.isLinux || stdenv.hostPlatform.isFreeBSD) "-lutil"
      } \
      ${lib.strings.optionalString stdenv.hostPlatform.isDarwin "-undefined dynamic_lookup"}
    ${lib.strings.optionalString stdenv.hostPlatform.isDarwin ''
      $CXX -std=c++17 src/unix/spawn-helper.cc -o spawn-helper
    ''}
    runHook postBuild
  '';
  installPhase = ''
    runHook preInstall
    mkdir -p $out/lib/node-pty
    cp pty.node $out/lib/node-pty/
    ${lib.strings.optionalString stdenv.hostPlatform.isDarwin "cp spawn-helper $out/lib/node-pty/"}
    install -Dm644 LICENSE "$out/share/licenses/node-pty/LICENSE"
    install -Dm644 addon-api/LICENSE.md \
      "$out/share/licenses/node-addon-api/LICENSE"
    runHook postInstall
  '';
  passthru = {
    inherit addonApi addonApiVersion;
    sourceRevision = revision;
    sourceArchive = finalAttrs.src;
    nativeDirectory = "${finalAttrs.finalPackage}/lib/node-pty";
    binding = "${finalAttrs.finalPackage}/lib/node-pty/pty.node";
    loader = ./lydell-loader.cjs;
    licenseDirectory = "${finalAttrs.finalPackage}/share/licenses";
    nodejs = nodejs_26;
    updateScript = callPackage ../update/npm.nix {
      attrPath = "node-pty";
      npmName = "@lydell/node-pty";
      repository = "microsoft/node-pty";
      filename = "pkgs/tools/node-pty/package.nix";
      sourceKind = "lydell";
    };
  };
  meta = {
    description = "Source-built native backend for @lydell/node-pty";
    license = lib.licenses.mit;
    platforms = lib.systems.doubles.unix;
  };
})
