{
  lib,
  callPackage,
  buildNpmPackage,
  fetchurl,
  nodejs_26,
  rollupBinding ? callPackage ./rollup.nix { },
  zlibWasm ? callPackage ./zlib.nix { },
}:
let
  revision = "9f42e4694a3f72dbdfe8186a2ff3e0f9a226014a";
in
buildNpmPackage (finalAttrs: {
  pname = "zip-js";
  version = "2.25.0";
  src = fetchurl {
    name = "zip.js-${finalAttrs.version}.tar.gz";
    url = "https://codeload.github.com/gildas-lormeau/zip.js/tar.gz/${revision}";
    hash = "sha256-87PIxJNSYBSvNdDqRgdxJw7iomuHJ4fYL7lbKV64Fk8=";
  };
  nodejs = nodejs_26;
  npmDepsHash = "sha256-mnalQeVThQwYc4bOoTQmJDnIqj1I00oJPuMOEliBcx0=";
  npmRebuildFlags = [ "--ignore-scripts" ];
  npmPackFlags = [ "--ignore-scripts" ];
  postConfigure = ''
    # The package embeds its WASM in generated JS as well as shipping two files
    rm -rf dist
    mkdir dist
    rm -f index.cjs index.min.js index-native.cjs index-native.min.js \
      lib/core/web-worker-inline-wasm.js lib/core/web-worker-inline-native.js \
      lib/core/zlib-streams-inline.js
    cp ${zlibWasm.wasm} lib/core/streams/zlib-wasm/zlib-streams.wasm
    cp ${rollupBinding.binding} node_modules/rollup/dist/rollup.node
    cp ${../rollup/native.cjs} node_modules/rollup/dist/native.js
    rm -rf node_modules/@rollup/rollup-*
  '';
  installPhase = ''
    runHook preInstall
    target="$out/lib/node_modules/@zip.js/zip.js"
    mkdir -p "$target"
    cp -r lib dist index* package.json LICENSE "$target/"
    cp ${zlibWasm.licenseFile} \
      "$target/lib/core/streams/zlib-wasm/LICENSE"
    runHook postInstall
  '';
  passthru = {
    inherit rollupBinding zlibWasm;
    sourceRevision = revision;
    sourceArchive = finalAttrs.src;
    moduleDirectory = "${finalAttrs.finalPackage}/lib/node_modules/@zip.js/zip.js";
    updateScript = callPackage ./update.nix { };
  };
  meta = {
    description = "ZIP.js with source-built WASM compression and encryption engines";
    homepage = "https://gildas-lormeau.github.io/zip.js";
    license = [
      lib.licenses.bsd3
      lib.licenses.zlib
    ];
    platforms = lib.systems.doubles.unix;
  };
})
