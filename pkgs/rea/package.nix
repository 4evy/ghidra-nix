{
  lib,
  buildPackages,
  callPackage,
  buildNpmPackage,
  fetchFromGitHub,
  writeShellScript,
  jq,
  nix,
  path,
  nix-update,
  nodejs_26,
  makeWrapper,
  ghidra,
  jdk25,
  frida ? callPackage ../tools/frida/package.nix { },
  nodePty ? callPackage ../tools/node-pty/package.nix { },
  rolldownBinding ? callPackage ../tools/rolldown/package.nix { },
  evmoleWasm,
  zipJs ? callPackage ../tools/zip-js/package.nix { },
  openpgpNode ? callPackage ../tools/openpgp/package.nix { },
  runtimeInputs ? [ ],
  toolEnvironment ? { },
}:
let
  jdk = ghidra.jdk or jdk25;
  lockedRolldownBinding = callPackage ./rolldown.nix { inherit rolldownBinding; };
  runtime = callPackage ./runtime.nix {
    rolldownBinding = lockedRolldownBinding;
    inherit
      ghidra
      frida
      nodePty
      evmoleWasm
      zipJs
      openpgpNode
      runtimeInputs
      toolEnvironment
      ;
    nodejs = nodejs_26;
    inherit jdk;
  };
in
buildNpmPackage (finalAttrs: {
  pname = "rea-agents";
  version = "6.10.1";
  src = fetchFromGitHub {
    owner = "morluto";
    repo = "rea";
    tag = "rea-agents-${finalAttrs.version}";
    hash = "sha256-2ulhZ2GXe1xOHKLNuJo9mTivy4OTiWP9VLHEXnpn5YI=";
  };
  # Preserve the full Android-tools build identity, including its pN suffix
  patches = [ ./adb.patch ];
  nodejs = nodejs_26;
  npmDepsHash = "sha256-cXQSwTmmu0sDcnFjpmdmaj01PU6gB0UZ+kp0T8EHKH4=";
  npmRebuildFlags = [ "--ignore-scripts" ];
  npmPackFlags = [ "--ignore-scripts" ];
  npmPruneFlags = [ "--ignore-scripts" ];
  nativeBuildInputs = [ makeWrapper ];
  inherit (runtime) env postInstall;
  postConfigure = ''
    node -e '
      const { version } = require("./node_modules/rolldown/package.json");
      if (version !== "${lockedRolldownBinding.version}") throw new Error(`Rolldown version mismatch: ''${version}`);
    '
    ${runtime.postConfigure}
  '';
  postPatch = ''
    # This downstream bridge is compiled and exercised against packaged Ghidra
    substituteInPlace src/ghidra/GhidraReleasePolicy.ts \
      --replace-fail 'SUPPORTED_GHIDRA_VERSION = "12.2"' 'SUPPORTED_GHIDRA_VERSION = "${ghidra.version}"' \
      --replace-fail 'SUPPORTED_GHIDRA_JAVA_MAJOR = 25' 'SUPPORTED_GHIDRA_JAVA_MAJOR = ${lib.versions.major jdk.version}'
    # Keep the worker's exact producer contract and reported identity aligned
    substituteInPlace src/evm/EvmoleProviderIdentity.ts \
      --replace-fail 'version: "evmole@0.9.3"' 'version: "evmole@${evmoleWasm.version}"'
    substituteInPlace src/evm/EvmoleInterfaceWorker.ts src/evm/EvmoleInterfaceProvider.ts \
      --replace-fail 'version: z.literal("0.9.3")' 'version: z.literal("${evmoleWasm.version}")'
    # Capture evidence records the decoder release actually used at runtime
    substituteInPlace src/browser/history/CaptureProviderIdentities.ts \
      --replace-fail 'zip.js@2.15.0' 'zip.js@${zipJs.version}'
  '';
  buildPhase = ''
    runHook preBuild
    # Use upstream's pinned portable compiler, not the downloaded tsrs executable
    node node_modules/typescript6/lib/tsc.js -p tsconfig.build.json
    node scripts/record-catalog-digests.mjs
    node scripts/record-mcp-catalog.mjs
    node scripts/record-cli-commands.mjs
    node scripts/bundle-runtime.mjs
    # REA's source loader needs Node's TypeScript transform, removed in Node 26
    ${lib.meta.getExe buildPackages.nodejs_24} scripts/generate-skill-metadata.mjs
    runHook postBuild
  '';
  doCheck = false;
  doInstallCheck = false;
  passthru = {
    rolldownBinding = lockedRolldownBinding;
    inherit
      frida
      nodePty
      evmoleWasm
      zipJs
      openpgpNode
      ghidra
      runtimeInputs
      toolEnvironment
      ;
    nodejs = nodejs_26;
    inherit jdk;
    moduleDirectory = "${finalAttrs.finalPackage}/lib/node_modules/rea-agents";
    updateScript = [
      (writeShellScript "update-rea" ''
        set -euo pipefail
        export NIX_PATH="nixpkgs=${path}''${NIX_PATH:+:$NIX_PATH}"
        ${lib.meta.getExe nix-update} --version-regex '^rea-agents-(.*)$' "$@" rea
        src=$(${nix}/bin/nix-build . -A rea.src --no-out-link)
        version=$(${lib.meta.getExe jq} -er '.packages["node_modules/rolldown"].version | strings' "$src/package-lock.json")
        ${lib.meta.getExe nix-update} --version "$version" \
          --override-filename pkgs/rea/rolldown.nix rea.rolldownBinding
      '')
    ];
  };
  meta = {
    description = "Reverse-engineering CLI and MCP server with native, application and runtime bridges";
    homepage = "https://github.com/morluto/rea";
    license = lib.licenses.mit;
    mainProgram = "rea";
    platforms = [
      "x86_64-linux"
      "aarch64-linux"
      "aarch64-darwin"
    ];
  };
})
