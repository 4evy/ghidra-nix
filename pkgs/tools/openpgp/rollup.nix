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
  version = "4.60.4";
  src = fetchurl {
    name = "rollup-${finalAttrs.version}.tar.gz";
    url = "https://codeload.github.com/rollup/rollup/tar.gz/refs/tags/v${finalAttrs.version}";
    hash = "sha256-wSkyTs74OhxNgpyLh2dRxypvot/nB/MvC1XDEc8p7pE=";
  };
  sourceRoot = "rollup-${finalAttrs.version}/rust";
  cargoHash = "sha256-TH9JG071YpqfsrtrrNn0qcJvTvfvtlpZrCck8cxzqoA=";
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
    description = "Source-built Rollup parser matching OpenPGP's locked JS bundler";
    license = lib.licenses.mit;
    platforms = lib.systems.doubles.unix;
  };
})
