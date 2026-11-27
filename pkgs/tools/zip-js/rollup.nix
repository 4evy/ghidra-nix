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
  buildAddon = buildRustNodeAddon {
    inherit rustPlatform stdenv;
  };
in
buildAddon (finalAttrs: {
  pname = "rollup-binding";
  version = "4.62.4";
  src = fetchurl {
    name = "rollup-${finalAttrs.version}.tar.gz";
    url = "https://codeload.github.com/rollup/rollup/tar.gz/refs/tags/v${finalAttrs.version}";
    hash = "sha256-wep0K8/jbkacQF5E36oHrU9QutX8WwmvLTbC/0tre3M=";
  };
  sourceRoot = "rollup-${finalAttrs.version}/rust";
  cargoHash = "sha256-W3q70+a/nnzdZV8pDe1EYAyZxVy1VQ1s4QlDbvA/LaQ=";
  nativeBuildInputs = [ cmake ];
  dontUseCmakeConfigure = true;
  cargoPackage = "bindings_napi";
  nodeAddonName = "rollup";
  doCheck = false;
  postInstall = ''
    install -Dm644 ../LICENSE.md "$out/share/licenses/rollup/LICENSE.md"
  '';
  passthru = {
    sourceArchive = finalAttrs.src;
    # Update the parser and npm dependency together from the owning lockfile
    updateScript = callPackage ./update.nix { };
  };
  meta = {
    description = "Source-built Rollup parser and hash Node-API binding";
    license = lib.licenses.mit;
    platforms = lib.systems.doubles.unix;
  };
})
