{
  lib,
  stdenv,
  rustPlatform,
  buildRustNodeAddon,
  fetchurl,
  cmake,
  nix-update-script,
}:
let
  buildAddon = buildRustNodeAddon {
    inherit rustPlatform stdenv;
  };
in
buildAddon (finalAttrs: {
  pname = "rolldown-binding";
  version = "1.3.4";
  src = fetchurl {
    name = "rolldown-${finalAttrs.version}.tar.gz";
    url = "https://codeload.github.com/rolldown/rolldown/tar.gz/refs/tags/v${finalAttrs.version}";
    hash = "sha256-wfmCTKNh12PqrX+sxTZtF8cMX2+z10pv79NmAZEhg2s=";
  };
  cargoHash = "sha256-yZNOvzwoh9hzzvItY5tZlhIRgQrFYMrHdt/brNeS+cU=";
  nativeBuildInputs = [ cmake ];
  dontUseCmakeConfigure = true;
  cargoPackage = "rolldown_binding";
  doCheck = false;
  postInstall = ''
    install -Dm644 LICENSE "$out/share/licenses/rolldown/LICENSE"
    install -Dm644 THIRD-PARTY-LICENSE \
      "$out/share/licenses/rolldown/THIRD-PARTY-LICENSE"
  '';
  passthru = {
    sourceArchive = finalAttrs.src;
    # nix-update refreshes cargoHash along with the source hash
    updateScript = nix-update-script {
      attrPath = "rolldown-binding";
      extraArgs = [ "--flake" ];
    };
  };
  meta = {
    description = "Source-built Rolldown Node-API binding";
    homepage = "https://rolldown.rs";
    license = lib.licenses.mit;
    platforms = lib.systems.doubles.unix;
  };
})
