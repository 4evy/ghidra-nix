{
  lib,
  stdenvNoCC,
  callPackage,
  fetchurl,
  rollupBinding ? callPackage ./rollup.nix { },
  zlibWasm ? callPackage ./zlib.nix { },
}:
let
  revision = "f580fba789eb5eae54eb559267735eb2ecd4bc2d";
  npmHash = "sha512-/ZRBU5LNmnmj/4SGnvSmYe5UMavqeOg4MvfoMhAr0CRQGpRITwOJ8QD+9ppCIEkuzXJVDz0pIc8ZHCXoKCio1Q==";
in
stdenvNoCC.mkDerivation (finalAttrs: {
  pname = "zip-js";
  version = "2.25.1";
  src = fetchurl {
    url = "https://registry.npmjs.org/@zip.js/zip.js/-/zip.js-${finalAttrs.version}.tgz";
    hash = npmHash;
  };
  dontUnpack = true;
  dontBuild = true;
  installPhase = ''
    runHook preInstall
    target="$out/lib/node_modules/@zip.js/zip.js"
    mkdir -p "$target"
    tar -xf "$src" --strip-components=1 -C "$target"
    cp ${zlibWasm.licenseFile} "$target/lib/core/streams/zlib-wasm/LICENSE"
    runHook postInstall
  '';
  passthru = {
    inherit rollupBinding zlibWasm;
    sourceRevision = revision;
    sourceArchive = fetchurl {
      name = "zip.js-${finalAttrs.version}.tar.gz";
      url = "https://codeload.github.com/gildas-lormeau/zip.js/tar.gz/${revision}";
      hash = "sha256-F6c22QF4xOJwy193gopl8RmFip3mKOAyyu74N8tjD3g=";
    };
    moduleDirectory = "${finalAttrs.finalPackage}/lib/node_modules/@zip.js/zip.js";
    updateScript = callPackage ./update.nix { };
  };
  meta = {
    description = "ZIP.js with WASM compression and encryption engines";
    homepage = "https://gildas-lormeau.github.io/zip.js";
    license = with lib.licenses; [
      bsd3
      zlib
    ];
    platforms = lib.platforms.unix;
  };
})
