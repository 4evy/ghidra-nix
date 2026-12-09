{
  lib,
  stdenvNoCC,
  fetchurl,
  callPackage,
}:
let
  revision = "6fc76bcf69fbe07b5ec532a7912772d28f1ea43a";
in
stdenvNoCC.mkDerivation (finalAttrs: {
  pname = "argon2id-wasm";
  version = "1.0.1";
  npmArchive = fetchurl {
    url = "https://registry.npmjs.org/argon2id/-/argon2id-${finalAttrs.version}.tgz";
    hash = finalAttrs.npmHash;
  };
  npmHash = "sha512-rsiD3lX+0L0CsiZARp3bf9EGxprtuWAT7PpiJd+Fk53URV0/USOQkBIP1dLTV8t6aui0ECbymQ9W9YCcTd6XgA==";
  dontUnpack = true;
  dontConfigure = true;
  dontBuild = true;
  installPhase = ''
    runHook preInstall
    target="$out/lib/node_modules/argon2id"
    mkdir -p "$target"
    tar -xf "$npmArchive" --strip-components=1 -C "$target"
    install -Dm644 "$target/LICENSE" "$out/share/licenses/argon2id/LICENSE"
    mv "$target/lib/wasm.c" "$out/share/licenses/argon2id/wasm.c"
    runHook postInstall
  '';
  passthru = {
    src = fetchurl {
      name = "argon2id-${finalAttrs.version}.tar.gz";
      url = "https://codeload.github.com/openpgpjs/argon2id/tar.gz/${revision}";
      hash = "sha256-n9CqLFf6Hr1AvbIttKAg2AtTnNFsnxU0TLqOt0TrYro=";
    };
    sourceRevision = revision;
    sourceArchive = finalAttrs.passthru.src;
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
    description = "Argon2id with upstream SIMD and scalar WASM engines";
    homepage = "https://github.com/openpgpjs/argon2id";
    license = [
      lib.licenses.mit
      lib.licenses.cc0
    ];
    platforms = lib.systems.doubles.unix;
    sourceProvenance = [ lib.sourceTypes.binaryBytecode ];
  };
})
