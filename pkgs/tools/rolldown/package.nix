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
  version = "1.5.0";
  src = fetchurl {
    name = "rolldown-${finalAttrs.version}.tar.gz";
    url = "https://codeload.github.com/rolldown/rolldown/tar.gz/refs/tags/v${finalAttrs.version}";
    hash = "sha256-J9ictrhPh8O30fbSZa3vGhaqLyUq0G9909cpngDIYZI=";
  };
  cargoHash = "sha256-wfafuBFbRtyrj3JcmQOcBkpleCKLoYamSOV+3DdnytI=";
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
      linux-x64-gnu = "sha512-5XRt2SsptsnJjGxudl25GNGj4+KQsnP3HuBiOnjspqwwwREz0kaYE5G1IbjrGp6KAWI7iV8AnwA73/Xaw5m5nw==";
      linux-arm64-gnu = "sha512-pzi7JtsrlMqIX0n4QJkU5hkJbAGhr3LXkrZB6RmUvKdTZ7YS7Wwg7A/SC/fa7Frz/1iofd1RPl2U/u2SaoiPzw==";
      darwin-arm64 = "sha512-/cjoSJ0hlNkhQXGFBLj1XYqBx8LuxSomWroAO4++ilW2hlq9kIwQuaipj2FZEqJEYNPFobDAYTdmKwPz3+lt0w==";
      darwin-x64 = "sha512-dPlXQVriHhueYf8+E4q9SpvRZx3lpYyCcMjjMhpOQUPwLS9s98RlrzAAUrS/9w2IjZV2lKpKVg7618Nij+Quyw==";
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
