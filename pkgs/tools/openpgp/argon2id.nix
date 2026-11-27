{
  lib,
  stdenvNoCC,
  fetchurl,
  emscripten,
  callPackage,
}:
let
  revision = "6fc76bcf69fbe07b5ec532a7912772d28f1ea43a";
in
stdenvNoCC.mkDerivation (finalAttrs: {
  pname = "argon2id-wasm";
  version = "1.0.1";
  src = fetchurl {
    name = "argon2id-${finalAttrs.version}.tar.gz";
    url = "https://codeload.github.com/openpgpjs/argon2id/tar.gz/${revision}";
    hash = "sha256-n9CqLFf6Hr1AvbIttKAg2AtTnNFsnxU0TLqOt0TrYro=";
  };
  nativeBuildInputs = [ emscripten ];
  dontConfigure = true;
  buildPhase = ''
    runHook preBuild
    export HOME="$TMPDIR"
    export EM_CACHE="$TMPDIR/emscripten-cache"
    export CI=1
    rm -rf dist
    mkdir dist
    bash build-wasm.sh
    runHook postBuild
  '';
  installPhase = ''
    runHook preInstall
    target="$out/lib/node_modules/argon2id"
    mkdir -p "$target/lib" "$target/dist" "$out/share/licenses/argon2id"
    cp index.js index.d.ts package.json LICENSE "$target/"
    cp lib/*.js lib/*.d.ts "$target/lib/"
    cp dist/simd.wasm dist/no-simd.wasm "$target/dist/"
    cp LICENSE "$out/share/licenses/argon2id/LICENSE"
    cp lib/wasm.c "$out/share/licenses/argon2id/wasm.c"
    runHook postInstall
  '';
  passthru = {
    sourceRevision = revision;
    sourceArchive = finalAttrs.src;
    moduleDirectory = "${finalAttrs.finalPackage}/lib/node_modules/argon2id";
    wasm = {
      simd = "${finalAttrs.finalPackage}/lib/node_modules/argon2id/dist/simd.wasm";
      scalar = "${finalAttrs.finalPackage}/lib/node_modules/argon2id/dist/no-simd.wasm";
    };
    licenseDirectory = "${finalAttrs.finalPackage}/share/licenses/argon2id";
    # OpenPGP's lockfile owns the version of the bundled WASM implementation
    updateScript = callPackage ./update.nix { };
  };
  meta = {
    description = "Argon2id with source-built SIMD and scalar WASM engines";
    homepage = "https://github.com/openpgpjs/argon2id";
    license = [
      lib.licenses.mit
      lib.licenses.cc0
    ];
    platforms = lib.systems.doubles.unix;
  };
})
