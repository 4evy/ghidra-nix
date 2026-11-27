{
  lib,
  stdenvNoCC,
  buildGhidraExtension,
  fetchFromGitHub,
  jdk25,
  ghidra,
  ghidra-sleigh,
  nix-update-script,
}:
let
  buildExtension = buildGhidraExtension {
    inherit stdenvNoCC ghidra;
    jdk = jdk25;
  };
in
buildExtension (finalAttrs: {
  pname = "ghidra-gamecube-loader";
  version = "1.3.1";
  extensionName = "GameCubeLoader";
  extensionFiles = [
    "Module.manifest"
    "data"
    "LICENSE"
  ];

  src = fetchFromGitHub {
    owner = "Cuyler36";
    repo = "Ghidra-GameCube-Loader";
    tag = finalAttrs.version;
    hash = "sha256-onzLJ1MwoWxyjHIHShJIcXnsua/794O5sFQo0Up9/cA=";
  };

  # Ghidra 12.2 needs typed loader options and inherited demangler state
  patches = [ ./api.patch ];

  nativeBuildInputs = [ ghidra-sleigh ];

  # Upstream's Gradle build fetches an unused LZ4 dependency and asks Git for
  # an archive filename. Compile against the installed Ghidra jars instead
  postBuild = ''
    sleigh data/languages/ppc_gekko_broadway.slaspec
  '';

  postInstall = ''
    substituteInPlace "$extensionRoot/extension.properties" \
      --replace-fail '@extname@' 'GameCubeLoader' \
      --replace-fail '@extversion@' '${ghidra.version}'
  '';

  passthru = {
    inherit ghidra;
    moduleRoot = "${finalAttrs.finalPackage}/lib/ghidra/Ghidra";
    updateScript = nix-update-script {
      attrPath = "ghidra-gamecube-loader";
      extraArgs = [ "--flake" ];
    };
    extensionName = "GameCubeLoader";
    languageId = "PowerPC:BE:32:Gekko_Broadway";
    compilerSpecId = "default";
  };

  meta = {
    description = "GameCube and Wii loaders with the Gekko/Broadway PowerPC language for Ghidra";
    homepage = "https://github.com/Cuyler36/Ghidra-GameCube-Loader";
    changelog = "https://github.com/Cuyler36/Ghidra-GameCube-Loader/releases/tag/${finalAttrs.version}";
    license = lib.licenses.asl20;
  };
})
