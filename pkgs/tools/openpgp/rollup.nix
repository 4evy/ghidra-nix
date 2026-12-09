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
    npmScope = "@rollup";
    npmPackage = "rollup";
    buildFromSource = buildRustNodeAddon { inherit rustPlatform stdenv; };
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
    npmHashes = {
      linux-x64-gnu = "sha512-Boiz5+MsaROEWDf+GGEwF8VMHGhlUoQMtIPjOgA5fv4osupqTVnJteQNKJwUcnUog2G55jYXH7KZFFiJe0TEzQ==";
      linux-arm64-gnu = "sha512-BFDEZMYfUvLn37ONE1yMBojPxnMlTFsdyNoqncT0qFq1mAfllL+ATMMJd8TeuVMiX84s1KbcxcZbXInmcO2mRg==";
      darwin-arm64 = "sha512-tua0TaJxMOB1R0V0RS1jFZ/RpURFDJIOR2A6jWwQeawuFyS4gBW+rntLRaQd0EQ4bd6Vp44Z2rXW+YYDBsj6IA==";
      darwin-x64 = "sha512-CSKq7MsP+5PFIcydhAiR1K0UhEI1A2jWXVKHPCBZ151yOutENwvnPocgVHkivu2kviURtCEB6zUQw0vs8RrhMg==";
    };
    sourceArchive = finalAttrs.src;
    # Update the parser and npm dependency together from the owning lockfile
    updateScript = callPackage ./update.nix { };
  };
  meta = {
    description = "Rollup parser matching OpenPGP's locked JS bundler";
    license = lib.licenses.mit;
    platforms = lib.systems.doubles.unix;
  };
})
