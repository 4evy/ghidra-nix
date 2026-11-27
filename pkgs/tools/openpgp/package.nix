{
  lib,
  callPackage,
  buildNpmPackage,
  fetchurl,
  nodejs_26,
  argon2Wasm ? callPackage ./argon2id.nix { },
  rollupBinding ? callPackage ./rollup.nix { },
}:
let
  revision = "804cf464668fa088e20f7d3fe4501e39aa4cd4e1";
in
buildNpmPackage (finalAttrs: {
  pname = "openpgp";
  version = "6.3.3";
  src = fetchurl {
    name = "openpgp-${finalAttrs.version}.tar.gz";
    url = "https://codeload.github.com/openpgpjs/openpgpjs/tar.gz/${revision}";
    hash = "sha256-VmN8yzyw9rtcd68Q6IsyJ198/SXWv+W7ExIZGfM80fU=";
  };
  nodejs = nodejs_26;
  npmDepsHash = "sha256-a7biIWzv0VNKwtRoLvo3FqD7RwX8N7YTn3KnSmbdql8=";
  npmRebuildFlags = [ "--ignore-scripts" ];
  npmPackFlags = [ "--ignore-scripts" ];
  postPatch = ''
    # Rollup embeds its banner in every bundle, including the minified outputs
    substituteInPlace rollup.config.js \
      --replace-fail 'new Date().toISOString()' \
        'new Date(Number(process.env.SOURCE_DATE_EPOCH) * 1000).toISOString()'
  '';
  postConfigure = ''
    # Never retain upstream bundles or either registry-provided WASM module
    rm -rf dist node_modules/argon2id
    cp -r ${argon2Wasm.moduleDirectory} node_modules/argon2id
    chmod -R u+w node_modules/argon2id

    # Rollup's native parser and JS must come from the same release
    node --input-type=module -e '
      import fs from "node:fs";
      const version = JSON.parse(fs.readFileSync("node_modules/rollup/package.json")).version;
      if (version !== "${rollupBinding.version}") throw new Error(`Rollup version mismatch: ''${version}`);
    '
    cp ${rollupBinding.binding} node_modules/rollup/dist/rollup.node
    cp ${../rollup/native.cjs} node_modules/rollup/dist/native.js
    rm -rf node_modules/@rollup/rollup-*
  '';
  postBuild = ''
    npm run build-types
  '';
  installPhase = ''
    runHook preInstall
    target="$out/lib/node_modules/openpgp"
    mkdir -p "$target" "$out/share/licenses/openpgp"
    cp -r dist package.json LICENSE "$target/"
    mkdir -p "$target/node_modules"
    cp -r node_modules/eckey-utils "$target/node_modules/"
    cp LICENSE "$out/share/licenses/openpgp/LICENSE"
    cp -r ${argon2Wasm.licenseDirectory} "$out/share/licenses/"
    for dependency in @noble/ciphers @noble/curves @noble/hashes \
      @openpgp/tweetnacl @openpgp/unbzip2-stream @openpgp/web-stream-tools \
      bn.js eckey-utils fflate; do
      licenseDir="$out/share/licenses/openpgp/$dependency"
      mkdir -p "$licenseDir"
      for notice in node_modules/"$dependency"/{LICENSE*,LICENCE*,COPYING*,UNLICENSE*,license*}; do
        if [ -f "$notice" ]; then
          cp "$notice" "$licenseDir/"
        fi
      done
    done
    runHook postInstall
  '';
  passthru = {
    inherit argon2Wasm rollupBinding;
    sourceRevision = revision;
    sourceArchive = finalAttrs.src;
    moduleDirectory = "${finalAttrs.finalPackage}/lib/node_modules/openpgp";
    updateScript = callPackage ./update.nix { };
  };
  meta = {
    description = "OpenPGP.js with source-built SIMD and scalar Argon2id WASM";
    homepage = "https://openpgpjs.org/";
    license = [
      lib.licenses.lgpl3Plus
      lib.licenses.mit
      lib.licenses.isc
      lib.licenses.cc0
      lib.licenses.unlicense
    ];
    platforms = lib.systems.doubles.unix;
  };
})
