{
  lib,
  stdenvNoCC,
  callPackage,
  fetchurl,
  argon2Wasm ? callPackage ./argon2id.nix { },
  rollupBinding ? callPackage ./rollup.nix { },
}:
let
  revision = "804cf464668fa088e20f7d3fe4501e39aa4cd4e1";
  npmHash = "sha512-W0foQI+Zb7/TCy7Z50gqZejYe3oJkiZJ9OSV4ImuRT8MmoKOJhtAMvRm6w9STlyYluLiuezG7+0Qdqbcmmx7ig==";
  # The Node bundle imports this one external dependency
  eckeyVersion = "0.7.14";
  eckeyHash = "sha512-s/mENS+mMnJjDSydy0muBQQHMTWJ1nPe8EiphANZrf+lv/1u35aP9WvWHTWqCBJ21blNIurGF7UoLjtaOpoCFw==";
  eckey = fetchurl {
    url = "https://registry.npmjs.org/eckey-utils/-/eckey-utils-${eckeyVersion}.tgz";
    hash = eckeyHash;
  };
in
stdenvNoCC.mkDerivation (finalAttrs: {
  pname = "openpgp";
  version = "6.3.3";
  src = fetchurl {
    url = "https://registry.npmjs.org/openpgp/-/openpgp-${finalAttrs.version}.tgz";
    hash = npmHash;
  };
  dontUnpack = true;
  dontBuild = true;
  installPhase = ''
    runHook preInstall
    target="$out/lib/node_modules/openpgp"
    dependency="$target/node_modules/eckey-utils"
    mkdir -p "$dependency" "$out/share/licenses/openpgp/eckey-utils"
    tar -xf "$src" --strip-components=1 -C "$target"
    tar -xf ${eckey} --strip-components=1 -C "$dependency"
    ln -s "$target/LICENSE" "$out/share/licenses/openpgp/LICENSE"
    # This release records its attribution in the README
    ln -s "$dependency/README.md" "$out/share/licenses/openpgp/eckey-utils/README.md"
    runHook postInstall
  '';
  passthru = {
    inherit argon2Wasm rollupBinding;
    sourceRevision = revision;
    sourceArchive = fetchurl {
      name = "openpgp-${finalAttrs.version}.tar.gz";
      url = "https://codeload.github.com/openpgpjs/openpgpjs/tar.gz/${revision}";
      hash = "sha256-VmN8yzyw9rtcd68Q6IsyJ198/SXWv+W7ExIZGfM80fU=";
    };
    moduleDirectory = "${finalAttrs.finalPackage}/lib/node_modules/openpgp";
    updateScript = callPackage ./update.nix { };
  };
  meta = {
    description = "OpenPGP.js with SIMD and scalar Argon2id WASM";
    homepage = "https://openpgpjs.org/";
    license = with lib.licenses; [
      lgpl3Plus
      mit
      isc
      cc0
      unlicense
    ];
    platforms = lib.platforms.unix;
  };
})
