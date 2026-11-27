{
  lib,
  stdenvNoCC,
  buildGhidraExtension,
  fetchFromGitHub,
  ghidra,
  nix-update-script,
}:
let
  buildExtension = buildGhidraExtension {
    inherit stdenvNoCC ghidra;
    jdk = ghidra.jdk;
  };
in
buildExtension (finalAttrs: {
  pname = "ghidra-nativeaot";
  version = "0-unstable-2026-05-26";

  src = fetchFromGitHub {
    owner = "Washi1337";
    repo = "ghidra-nativeaot";
    rev = "effeb734fc570c32650f88b159608979dc7b423e";
    hash = "sha256-ZleuiPZYrK9CH2/689iLttbYiFuU12rg6D8myu/ugs4=";
  };

  extensionName = "ghidra-nativeaot";
  extensionFiles = [
    "Module.manifest"
    "data"
    "ghidra_scripts"
  ];
  javaRelease = 21;
  javacFlags = [
    "-J-Xmx512m"
    "-J-XX:ActiveProcessorCount=1"
    "-proc:none"
  ];

  # The extension has no dependencies outside the selected Ghidra installation
  postCompile = ''
    cp LICENSE.md build/classes/LICENSE-ghidra-nativeaot.md
    substituteInPlace extension.properties \
      --replace-fail '@extname@' 'ghidra-nativeaot' \
      --replace-fail '@extversion@' '${ghidra.version}'
  '';

  postInstall = ''
    mkdir -p "$out/share/java"
    ln -s "$extensionRoot/lib/"${lib.strings.escapeShellArg finalAttrs.jarName} \
      "$out/share/java/ghidra-nativeaot.jar"
    install -Dm644 LICENSE.md \
      "$out/share/licenses/ghidra-nativeaot/LICENSE"
  '';

  passthru = {
    inherit ghidra;
    updateScript = nix-update-script {
      attrPath = "ghidra-nativeaot";
      extraArgs = [
        "--flake"
        "--version=branch"
      ];
    };
    moduleRoot = "${finalAttrs.finalPackage}/lib/ghidra/Ghidra";
    extensionDirectory = "${finalAttrs.finalPackage}/lib/ghidra/Ghidra/Extensions/ghidra-nativeaot";
    jar = "${finalAttrs.finalPackage}/share/java/ghidra-nativeaot.jar";
    licenseFile = "${finalAttrs.finalPackage}/share/licenses/ghidra-nativeaot/LICENSE";
  };
  meta = {
    description = "Ghidra analyzer and metadata browser for .NET NativeAOT binaries";
    homepage = "https://github.com/Washi1337/ghidra-nativeaot";
    license = lib.licenses.mit;
    inherit (ghidra.meta) platforms;
  };
})
