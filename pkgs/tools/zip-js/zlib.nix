{
  lib,
  stdenvNoCC,
  fetchurl,
  emscripten,
  binaryen,
  callPackage,
}:
let
  revision = "ff804b00e19b92715b86951c6847dc4ae65f6f87";
  zlibRevision = "5a82f71ed1dfc0bec044d9702463dbdf84ea3b71";
  zlib = fetchurl {
    name = "zlib-source.tar.gz";
    url = "https://codeload.github.com/madler/zlib/tar.gz/${zlibRevision}";
    hash = "sha256-VFd7PmTbPYUmjpCWCfqsFBDYFjdrA3oaQVQY+H81gU0=";
  };
in
stdenvNoCC.mkDerivation (finalAttrs: {
  pname = "zlib-streams-zip-wasm";
  version = "1.4.0";
  src = fetchurl {
    name = "zlib-streams-${finalAttrs.version}.tar.gz";
    url = "https://codeload.github.com/gildas-lormeau/zlib-streams/tar.gz/${revision}";
    hash = "sha256-/S4wWGEbM0uHutEt1Zuk2wwnrCeGWQQ1m3XrdZCrOys=";
  };
  nativeBuildInputs = [
    emscripten
    binaryen
  ];
  dontConfigure = true;
  postUnpack = ''
    tar xf ${zlib} -C "$sourceRoot/src/zlib" --strip-components=1
  '';
  buildPhase = ''
    runHook preBuild
    export HOME="$TMPDIR"
    export EM_CACHE="$TMPDIR/emscripten-cache"
    rm -f dist/*.wasm
    make dist/zip-module.wasm EMCC=emcc WASM_OPT=${binaryen}/bin/wasm-opt
    runHook postBuild
  '';
  installPhase = ''
    runHook preInstall
    install -Dm644 dist/zip-module.wasm $out/lib/zip-module.wasm
    install -Dm644 LICENSE $out/share/licenses/zlib-streams/LICENSE
    runHook postInstall
  '';
  passthru = {
    sourceRevision = revision;
    sourceArchive = finalAttrs.src;
    zlibSource = zlib;
    inherit zlibRevision;
    wasm = "${finalAttrs.finalPackage}/lib/zip-module.wasm";
    licenseFile = "${finalAttrs.finalPackage}/share/licenses/zlib-streams/LICENSE";
    # Resolve both the npm publication and its exact zlib submodule revision
    updateScript = callPackage ../update/npm.nix {
      attrPath = "zip-js.zlibWasm";
      npmName = "zlib-streams";
      repository = "gildas-lormeau/zlib-streams";
      filename = "pkgs/tools/zip-js/zlib.nix";
      sourceKind = "zlib";
    };
  };
  meta = {
    description = "Source-built ZIP.js compression, Deflate64 and AES WASM engine";
    license = [
      lib.licenses.bsd3
      lib.licenses.zlib
    ];
    platforms = lib.systems.doubles.unix;
  };
})
