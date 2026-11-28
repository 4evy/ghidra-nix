{
  lib,
  stdenv,
  buildNpmPackage,
  fetchNpmDeps,
  fetchurl,
  nodejs_24,
}:
let
  release = import ./source.nix;
  inherit (release) version;
  asset = release.platforms.${stdenv.hostPlatform.system}.node;
  binding = fetchurl {
    url = "https://github.com/frida/frida/releases/download/${version}/frida-v${version}-napi-v8-${asset.target}.tar.gz";
    inherit (asset) hash;
  };
  lockfile = fetchurl {
    url = "https://raw.githubusercontent.com/frida/frida-node/${release.lockRevision}/package-lock.json";
    hash = release.lockHash;
  };
in
buildNpmPackage (finalAttrs: {
  pname = "frida-node";
  inherit version;
  src = fetchurl {
    url = "https://registry.npmjs.org/frida/-/frida-${version}.tgz";
    hash = release.npmHash;
  };
  npmDeps = fetchNpmDeps {
    name = "frida-node-npm-deps";
    inherit (finalAttrs) src postPatch dontConfigure;
    hash = release.npmDepsHash;
  };
  nodejs = nodejs_24;
  postPatch = ''
    cp ${lockfile} package-lock.json
  '';
  # Frida's install script falls back to a full source build; never run it
  npmInstallFlags = [ "--omit=dev" ];
  npmRebuildFlags = [ "--ignore-scripts" ];
  dontConfigure = true;
  dontBuild = true;
  dontStrip = true;
  dontPatchELF = true;

  installPhase = ''
    runHook preInstall
    tar -xzf ${binding} build/frida_binding.node
    mkdir -p "$out/lib/node_modules/frida"
    cp -r build node_modules package.json README.md "$out/lib/node_modules/frida/"
    runHook postInstall
  '';

  passthru = {
    inherit binding lockfile;
    moduleDirectory = "${finalAttrs.finalPackage}/lib/node_modules/frida";
  };
  meta = {
    description = "Official prebuilt Frida Node.js bindings";
    homepage = "https://frida.re";
    license = [
      lib.licenses.lgpl2Plus
      lib.licenses.wxWindowsException31
    ];
    platforms = builtins.attrNames release.platforms;
    sourceProvenance = [
      lib.sourceTypes.fromSource
      lib.sourceTypes.binaryNativeCode
    ];
  };
})
