{
  lib,
  stdenvNoCC,
  fetchurl,
  wasm-bindgen-cli_0_2_130,
  callPackage,
}:
let
  revision = "763f2984f6be5ea33636336e804022c75318a260";
in
stdenvNoCC.mkDerivation (finalAttrs: {
  pname = "evmole-wasm";
  version = "0.10.1";

  npmArchive = fetchurl {
    url = "https://registry.npmjs.org/evmole/-/evmole-${finalAttrs.version}.tgz";
    hash = finalAttrs.npmHash;
  };
  npmHash = "sha512-kSN/g/Wi4vXNJPV7jgV1TrKSFKCJuaNiBs2rvCDv5+mzRaHkM7inImkRhqQKHdLx41TCIsWKzAaDihVMf06iTg==";

  dontUnpack = true;
  dontConfigure = true;
  dontBuild = true;
  installPhase = ''
    runHook preInstall
    target="$out/lib/node_modules/evmole"
    mkdir -p "$target"
    tar -xf "$npmArchive" --strip-components=1 -C "$target"
    install -Dm644 "$target/LICENSE" "$out/share/licenses/evmole/LICENSE"
    runHook postInstall
  '';

  passthru = {
    src = fetchurl {
      url = "https://github.com/cdump/evmole/archive/${revision}.tar.gz";
      hash = "sha256-KlI+kWL/pMxeBu22du030eHQ7oAEFDwBpfRUl2Biwxs=";
    };
    sourceRevision = revision;
    sourceArchive = finalAttrs.passthru.src;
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
    description = "EVM bytecode analysis WebAssembly and JavaScript bindings";
    homepage = "https://github.com/cdump/evmole";
    license = lib.licenses.mit;
    platforms = lib.systems.doubles.unix;
    sourceProvenance = [ lib.sourceTypes.binaryBytecode ];
  };
})
