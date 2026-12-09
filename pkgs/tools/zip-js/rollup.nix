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
    npmHashes = {
      linux-x64-gnu = "sha512-W69hukhZ3KKNRCaMIEzKvcFye42hh0FE1+YoYaf5+Ikacuftoco6yO/xouz0hc5d5W/s3yBro5jRiuEE/Q5vUw==";
      linux-arm64-gnu = "sha512-CcnXHWnXg69g+DX5VWL3FHts3qMRN2uVEHX+BZvGLdd07/gXkn3ePjYtO1LDJvxkGKVHMclKBRa1QUTH+6toYQ==";
      darwin-arm64 = "sha512-krw5uS2STmvJ02x0uTXHbqQNuz+9eZ1iw+qXk9dmW2gvV4jV7O2hEoOnuhFrpOPiel1mBFtqbxYZZtC46hXLOw==";
      darwin-x64 = "sha512-wsTxtgApb4PrOsNJIm0FZ1h3WvCC+k9uxLJ4ad75hgoS4NiRes2SoJFlDAyMwiUY8IssDqGcHbXuN0sx1tfF1A==";
    };
    sourceArchive = finalAttrs.src;
    # Update the parser and npm dependency together from the owning lockfile
    updateScript = callPackage ./update.nix { };
  };
  meta = {
    description = "Rollup parser and hash Node-API binding";
    license = lib.licenses.mit;
    platforms = lib.systems.doubles.unix;
  };
})
