{
  lib,
  stdenv,
  nodejs,
  jdk,
  procps,
  ghidra,
  frida,
  nodePty,
  rolldownBinding,
  evmoleWasm,
  zipJs,
  openpgpNode,
  runtimeInputs,
  toolEnvironment,
}:
let
  installModules = ''
    # Replace complete modules so their manifests describe the compiled release
    rm -rf "$moduleDirectory/frida" "$moduleDirectory/evmole" \
      "$moduleDirectory/@zip.js/zip.js" "$moduleDirectory/openpgp" \
      "$moduleDirectory/@lydell/node-pty/native"
    cp -r ${frida.moduleDirectory} ${evmoleWasm.moduleDirectory} \
      ${openpgpNode.moduleDirectory} "$moduleDirectory/"
    mkdir -p "$moduleDirectory/@zip.js"
    cp -r ${zipJs.moduleDirectory} "$moduleDirectory/@zip.js/"
    chmod -R u+w "$moduleDirectory/frida" "$moduleDirectory/evmole" \
      "$moduleDirectory/@zip.js/zip.js" "$moduleDirectory/openpgp"
    mkdir -p "$moduleDirectory/@lydell/node-pty/native"
    cp ${nodePty.nativeDirectory}/* "$moduleDirectory/@lydell/node-pty/native/"
    cp ${nodePty.loader} "$moduleDirectory/@lydell/node-pty/requireBinary.js"
    rm -rf "$moduleDirectory"/@lydell/node-pty-* \
      "$moduleDirectory"/@rolldown/binding-*
  '';
in
{
  env = {
    HUSKY = "0";
    NAPI_RS_NATIVE_LIBRARY_PATH = rolldownBinding.binding;
  };
  postConfigure = ''
    moduleDirectory=node_modules
    ${installModules}
    substituteInPlace "$moduleDirectory/@lydell/node-pty/unixTerminal.js" \
      --replace-fail '"@lydell/node-pty-" + process.platform + "-" + process.arch + "/spawn-helper"' '"./native/spawn-helper"'
  '';
  postInstall = ''
    mkdir -p "$out/share/licenses"
    cp -r ${nodePty.licenseDirectory}/. "$out/share/licenses/"
    # Pruning can restore locked registry releases and optional native prebuilds
    modulePath="$out/lib/node_modules/rea-agents"
    moduleDirectory="$modulePath/node_modules"
    ${installModules}
    # The same locked JS is either already patched or restored by npm prune
    substituteInPlace "$moduleDirectory/@lydell/node-pty/unixTerminal.js" \
      --replace-quiet '"@lydell/node-pty-" + process.platform + "-" + process.arch + "/spawn-helper"' '"./native/spawn-helper"'
    rm -rf "$moduleDirectory/@esbuild"
    for command in rea rea-agents; do
      wrapProgram "$out/bin/$command" \
        --set-default GHIDRA_INSTALL_DIR "${ghidra.installDirectory}" \
        --set-default REA_ANALYSIS_PROVIDER "ghidra" \
        --set-default NIX_GHIDRAHOME "${ghidra.moduleRoot}" \
        --set-default JAVA_HOME "${jdk.home}" \
        --prefix PATH : ${
          lib.strings.makeBinPath (
            [
              nodejs
              jdk
            ]
            ++ lib.lists.optional stdenv.hostPlatform.isLinux procps
            ++ runtimeInputs
          )
        } \
        ${lib.strings.escapeShellArgs (
          lib.lists.concatLists (
            lib.attrsets.mapAttrsToList (name: value: [
              "--set-default"
              name
              value
            ]) toolEnvironment
          )
        )}
    done
  '';
}
