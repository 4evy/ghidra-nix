{
  lib,
  stdenvNoCC,
  buildGhidraExtension,
  jdk25,
  ghidra,
  source,
}:
(buildGhidraExtension {
  inherit stdenvNoCC ghidra;
  jdk = jdk25;
})
  (finalAttrs: {
    pname = "ghidra-mcp-extension";
    inherit (source) version src;
    extensionName = "GhidraMCP";
    extensionFiles = [ "build/classes/Module.manifest" ];
    extensionProperties = "build/classes/extension.properties";
    jarFlags = [
      "--manifest"
      "build/manifest"
    ];

    patches = [ ./http.patch ];

    # Compile against the packaged Ghidra JARs without pulling test dependencies
    postCompile = ''
      ${lib.strings.concatMapStringsSep "\n"
        (resource: ''
          substituteInPlace ${lib.strings.escapeShellArg resource} \
            --replace-fail "\''${project.version}" '${finalAttrs.version}' \
            --replace-fail "\''${ghidra.version}" '${ghidra.version}'
        '')
        [
          "build/classes/extension.properties"
          "build/classes/com/xebyte/version.properties"
        ]
      }
      substituteInPlace build/classes/com/xebyte/version.properties \
        --replace-fail "\''${build.timestamp}" '19700101-000000' \
        --replace-fail "\''${build.number}" '19700101-000000'
      cp build/classes/META-INF/MANIFEST.MF build/manifest
      rm build/classes/META-INF/MANIFEST.MF
    '';

    postInstall = ''
      install -Dm644 LICENSE "$out/share/licenses/ghidra-mcp/LICENSE"
      install -Dm644 NOTICE "$out/share/licenses/ghidra-mcp/NOTICE"
    '';
    passthru = {
      inherit source;
      inherit (source) updateScript;
      moduleRoot = "${finalAttrs.finalPackage}/lib/ghidra/Ghidra";
    };
    meta = {
      description = "GhidraMCP GUI extension and headless HTTP server classes";
      homepage = "https://github.com/bethington/ghidra-mcp";
      changelog = "https://github.com/bethington/ghidra-mcp/releases/tag/v${finalAttrs.version}";
      license = lib.licenses.asl20;
    };
  })
