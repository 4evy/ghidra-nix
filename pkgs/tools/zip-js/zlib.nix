{
  lib,
  stdenvNoCC,
  fetchurl,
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
  npmArchive = fetchurl {
    url = "https://registry.npmjs.org/zlib-streams/-/zlib-streams-${finalAttrs.version}.tgz";
    hash = finalAttrs.npmHash;
  };
  npmHash = "sha512-sCDPmtkJtmgv4p7ZmZdhpdMlFMi93jHZOwOhykxDdPJfH0wQCZQDcMY3Fbit0eUfQzUWpIdvIiElskdG3Q1hiA==";
  dontUnpack = true;
  dontConfigure = true;
  dontBuild = true;
  installPhase = ''
    runHook preInstall
    tar -xf "$npmArchive" --strip-components=1 package/dist/zip-module.wasm package/LICENSE
    install -Dm644 dist/zip-module.wasm $out/lib/zip-module.wasm
    install -Dm644 LICENSE $out/share/licenses/zlib-streams/LICENSE
    runHook postInstall
  '';
  passthru = {
    src = fetchurl {
      name = "zlib-streams-${finalAttrs.version}.tar.gz";
      url = "https://codeload.github.com/gildas-lormeau/zlib-streams/tar.gz/${revision}";
      hash = "sha256-/S4wWGEbM0uHutEt1Zuk2wwnrCeGWQQ1m3XrdZCrOys=";
    };
    sourceRevision = revision;
    sourceArchive = finalAttrs.passthru.src;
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
    description = "ZIP.js compression, Deflate64 and AES WASM engine";
    license = [
      lib.licenses.bsd3
      lib.licenses.zlib
    ];
    platforms = lib.systems.doubles.unix;
    sourceProvenance = [ lib.sourceTypes.binaryBytecode ];
  };
})
