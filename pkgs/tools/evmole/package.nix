{
  lib,
  rustPlatform,
  fetchurl,
  wasm-bindgen-cli_0_2_130,
  binaryen,
  esbuild,
  lld,
  callPackage,
}:
let
  revision = "763f2984f6be5ea33636336e804022c75318a260";
in
rustPlatform.buildRustPackage (finalAttrs: {
  pname = "evmole-wasm";
  version = "0.10.1";

  src = fetchurl {
    url = "https://github.com/cdump/evmole/archive/${revision}.tar.gz";
    hash = "sha256-KlI+kWL/pMxeBu22du030eHQ7oAEFDwBpfRUl2Biwxs=";
  };
  cargoHash = "sha256-AXYAIUVtr6KDW8KF8/NyRz7VQRJTIyUajrr0q8KbHhg=";

  nativeBuildInputs = [
    wasm-bindgen-cli_0_2_130
    binaryen
    esbuild
    lld
  ];
  doCheck = false;
  dontCargoInstall = true;
  dontStrip = true;
  auditable = false;

  # Nixpkgs Rust includes the wasm32 standard library alongside the host one
  # Bindgen must match Cargo.lock rather than the default CLI in Nixpkgs
  buildPhase = ''
    runHook preBuild
    cargo build --frozen --offline --release --jobs "$NIX_BUILD_CORES" \
      --target wasm32-unknown-unknown --features javascript --lib
    mkdir -p javascript/dist
    wasm-bindgen --target web --out-dir javascript/dist \
      --out-name evmole target/wasm32-unknown-unknown/release/evmole.wasm
    wasm-opt -O --enable-bulk-memory javascript/dist/evmole_bg.wasm \
      -o javascript/dist/evmole_bg.wasm
    esbuild javascript/src/evmole_node.cjs --bundle --platform=node \
      --format=cjs --outfile=javascript/dist/evmole_node.cjs
    esbuild javascript/src/evmole_esm.js --bundle --platform=browser \
      --format=esm --target=esnext --outfile=javascript/dist/evmole.mjs
    cp javascript/src/{evmole_node.mjs,evmole_wasm_import.js,agent_api.mjs,evmole_cli.mjs,evmole_main.d.mts,evmole_main.d.cts} \
      javascript/dist/
    chmod +x javascript/dist/evmole_cli.mjs
    mkdir -p javascript/dist/schemas
    cp agent/schemas/*.json javascript/dist/schemas/
    runHook postBuild
  '';

  installPhase = ''
    runHook preInstall
    target="$out/lib/node_modules/evmole"
    mkdir -p "$target" "$out/share/licenses/evmole"
    cp -r javascript/dist javascript/package.json javascript/README.md LICENSE "$target/"
    install -m644 LICENSE "$out/share/licenses/evmole/LICENSE"
    runHook postInstall
  '';

  passthru = {
    sourceRevision = revision;
    sourceArchive = finalAttrs.src;
    moduleDirectory = "${finalAttrs.finalPackage}/lib/node_modules/evmole";
    distDirectory = "${finalAttrs.finalPackage}/lib/node_modules/evmole/dist";
    wasm = "${finalAttrs.finalPackage}/lib/node_modules/evmole/dist/evmole_bg.wasm";
    nodeModule = "${finalAttrs.finalPackage}/lib/node_modules/evmole/dist/evmole_node.mjs";
    browserModule = "${finalAttrs.finalPackage}/lib/node_modules/evmole/dist/evmole.mjs";
    wasmBindgen = wasm-bindgen-cli_0_2_130;
    updateScript = callPackage ../update/npm.nix {
      attrPath = "evmole-wasm";
      npmName = "evmole";
      repository = "cdump/evmole";
      filename = "pkgs/tools/evmole/package.nix";
      sourceKind = "evmole";
    };
  };

  meta = {
    description = "Source-built EVM bytecode analysis WebAssembly and JavaScript bindings";
    homepage = "https://github.com/cdump/evmole";
    license = lib.licenses.mit;
    platforms = lib.systems.doubles.unix;
  };
})
