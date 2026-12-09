{
  lib,
  stdenvNoCC,
  callPackage,
  copyDesktopItems,
  desktopToDarwinBundle,
  makeBinaryWrapper,
  core,
  knowledge,
  extensionCatalog,
  ghidraZ3,
  ghidraJython,
  withPlatformKnowledge,
}:
let
  launchers = callPackage ./launchers.nix {
    jdk25 = core.jdk;
    inherit (core) pythonPackages;
  };
in
stdenvNoCC.mkDerivation (finalAttrs: {
  pname = "ghidra";
  inherit (core)
    version
    outputs
    meta
    ;
  dontUnpack = true;
  dontBuild = true;
  nativeBuildInputs = [
    makeBinaryWrapper
    copyDesktopItems
  ]
  ++ lib.optional stdenvNoCC.hostPlatform.isDarwin desktopToDarwinBundle;
  desktopItems = core.clientDesktopItems;
  installPhase = ''
    runHook preInstall
    root="$out/lib/ghidra"
    mkdir -p "$out" "$sdk"
    cp -rs --no-preserve=mode ${core}/. "$out/"
    ${lib.optionalString withPlatformKnowledge ''
      cp -rs --no-preserve=mode ${knowledge} "$root/Ghidra/Features/PlatformKnowledge"
    ''}
    # Launch scripts resolve argv[0]; Java and PyGhidra canonicalize Utility.jar
    # to locate the primary installation. Keep these files in the composed tree
    for path in ${lib.escapeShellArgs (builtins.attrValues launchers.executables)} \
      Ghidra/Framework/Utility/lib/Utility.jar; do
      cp --remove-destination "${core.installDirectory}/$path" "$root/$path"
    done
    for output in doc server extensions; do mkdir -p "''${!output}"; done
    ln -s ${core.doc}/* "$doc/"
    ln -s ${core.server}/* "$server/"
    ln -s ${core.extensions}/* "$extensions/"
    ${launchers.postFixup}
    cp -rs --no-preserve=mode ${core.sdk}/. "$sdk/"
    cp -rs --no-clobber --no-preserve=mode "$root/"* "$sdk/lib/ghidra/"
    runHook postInstall
  '';
  passthru = removeAttrs core.passthru [ "clientDesktopItems" ] // {
    inherit core;
    inherit (core.ghidraSource) src;
    dependencies = core.dependencies // {
      z3 = ghidraZ3;
      jython = ghidraJython;
    };
    inherit (launchers) executables;
    platformHeaders = knowledge.headers;
    platformKnowledge = knowledge;
    installDirectory = "${finalAttrs.finalPackage}/lib/ghidra";
    moduleRoot = "${finalAttrs.finalPackage}/lib/ghidra/Ghidra";
    extensionSet = extensionCatalog;
    inherit (callPackage ../extensions/build.nix { ghidra = finalAttrs.finalPackage; })
      buildGhidraExtension
      buildGhidraScripts
      ;
    withExtensions = callPackage ../extensions/with.nix {
      ghidra = finalAttrs.finalPackage;
      extensions = extensionCatalog;
    };
  };
})
