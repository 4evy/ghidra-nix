{
  lib,
  stdenv,
  rustPlatform,
  buildRustNodeAddon,
  fetchurl,
  cmake,
  callPackage,
}:
let
  buildAddon = callPackage ../rollup/prebuilt.nix { } {
    npmScope = "@rolldown";
    npmPackage = "binding";
    npmFileBase = "rolldown-binding";
    buildFromSource = buildRustNodeAddon { inherit rustPlatform stdenv; };
  };
in
buildAddon (finalAttrs: {
  pname = "rolldown-binding";
  version = "1.4.0";
  src = fetchurl {
    name = "rolldown-${finalAttrs.version}.tar.gz";
    url = "https://codeload.github.com/rolldown/rolldown/tar.gz/refs/tags/v${finalAttrs.version}";
    hash = "sha256-nMN8AfFRxFs8e9IHtSQpQSn0zztyzf70QRtui5m3jVI=";
  };
  cargoHash = "sha256-mgoKYwjs0knidcUfV4GEe0DZsZvivh8O6+arwzmZqh8=";
  nativeBuildInputs = [ cmake ];
  dontUseCmakeConfigure = true;
  cargoPackage = "rolldown_binding";
  nodeAddonName = "rolldown_binding";
  doCheck = false;
  postInstall = ''
    install -Dm644 LICENSE "$out/share/licenses/rolldown/LICENSE"
    install -Dm644 THIRD-PARTY-LICENSE \
      "$out/share/licenses/rolldown/THIRD-PARTY-LICENSE"
  '';
  passthru = {
    npmHashes = {
      linux-x64-gnu = "sha512-ORhO42q6+vHmpu9jns2WB3WoBYGLJLJYqtFJLRow0J+WqdGls0W6WTfYIPS6U0/j4JRzkcdH/KEAi1Pa83mcjQ==";
      linux-arm64-gnu = "sha512-OLLIjbthXdV25tvt0t/Jg1lOQb3BIIBRd3FwBpIR8w5pLJW5RkWwEEU6izcmh8kTBFOz79MKukqNrt5BNuYLCw==";
      darwin-arm64 = "sha512-vROGxLbehwpEJznzoVmAt6unArrRCBVTXAaBnldxHCASDhenMULoPjqZzkWwnQ3/20C/pERj/adTTr9PQynl6w==";
      darwin-x64 = "sha512-A12NhHpNYUBQn6zyQ3Di58VvGdcJID2Knd0+fjOiEA9AnOYl/A4D61skc/J/2DNU4XUB6v59ALhuJQwPUFxXXw==";
    };
    sourceArchive = finalAttrs.src;
    updateScript = callPackage ./update.nix { } {
      attrPath = "rolldown-binding";
      filename = "pkgs/tools/rolldown/package.nix";
    };
  };
  meta = {
    description = "Rolldown Node-API binding";
    homepage = "https://rolldown.rs";
    license = lib.licenses.mit;
    platforms = lib.systems.doubles.unix;
  };
})
