{
  lib,
  rustPlatform,
  fetchurl,
  nix-update-script,
}:
let
  revision = "587c4b75a06a1cca57b83f9079aadb9201d95817";
in
rustPlatform.buildRustPackage (finalAttrs: {
  pname = "wakaru";
  version = "1.18.0";

  src = fetchurl {
    url = "https://github.com/pionxzh/wakaru/archive/${revision}.tar.gz";
    hash = "sha256-zBcmHT5Z4dhBifqz1M9rDmd3zcQdMlukdJac/XqnqwY=";
    passthru.rev = revision;
  };

  # Includes the pinned Oxc formatter sources and mimalloc's native C sources
  cargoHash = "sha256-28BDqwGAOaZzbQxBmY19fjeB1U+JnFH4bbo4l6XBdjI=";
  cargoBuildFlags = [
    "-p"
    "wakaru-cli"
  ];
  doCheck = false;

  postInstall = ''
    install -Dm644 LICENSE "$out/share/licenses/wakaru/LICENSE"
    install -Dm644 docs/cli.md "$out/share/doc/wakaru/cli.md"
    install -Dm644 \
      crates/core/tests/bundles/webpack-gen/dist/wp5-cjs-min/bundle.js \
      "$out/share/wakaru/fixtures/webpack5.js"
  '';

  passthru = {
    binary = "${finalAttrs.finalPackage}/bin/wakaru";
    smokeFixture = "${finalAttrs.finalPackage}/share/wakaru/fixtures/webpack5.js";
    sourceRevision = revision;
    sourceArchive = finalAttrs.src;
    cargoDeps = finalAttrs.cargoDeps;
    updateScript = nix-update-script {
      attrPath = "wakaru";
      extraArgs = [
        "--flake"
        "--override-filename"
        "pkgs/tools/wakaru/package.nix"
      ];
    };
  };

  meta = {
    description = "JavaScript decompiler and bundle unpacker";
    homepage = "https://github.com/pionxzh/wakaru";
    changelog = "https://github.com/pionxzh/wakaru/blob/v${finalAttrs.version}/CHANGELOG.md";
    license = lib.licenses.asl20;
    mainProgram = "wakaru";
    platforms = [
      "x86_64-linux"
      "aarch64-linux"
      "aarch64-darwin"
    ];
  };
})
