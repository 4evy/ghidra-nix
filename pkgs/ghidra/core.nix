{
  lib,
  stdenv,
  stdenvNoCC,
  autoPatchelfHook,
  unzip,
  python315,
  gradle_9,
  jdk25,
  lzfse,
  ghidraBase,
  ghidraSource,
  ghidraNative,
  ghidraBsimPostgresql,
  ghidraJna,
  ghidraFlatlaf,
  jpype1,
  pythonPackages,
}:
let
  inherit (ghidraSource)
    distroDirectory
    distroPrefix
    releaseName
    version
    ;
  inherit (stdenv) hostPlatform;
  platform =
    {
      x86_64-linux = "linux_x86_64";
      aarch64-linux = "linux_arm_64";
      aarch64-darwin = "mac_arm_64";
    }
    .${hostPlatform.system};
  # The upstream ZIP only includes Unix executables for x86_64 Linux
  needsNativeTools = platform != "linux_x86_64";
  builder = if needsNativeTools then stdenv else stdenvNoCC;
  bsimPostgresql = ghidraBsimPostgresql.postgresql.withPackages (_: [ ghidraBsimPostgresql ]);
  installConfig = {
    inherit platform;
    nativeLinks = {
      "Ghidra/Features/Decompiler/os/${platform}/decompile" = ghidraNative.decompiler;
      "Ghidra/Features/Decompiler/os/${platform}/sleigh" = ghidraNative.sleighCompiler;
      "Ghidra/Features/BSim/os/${platform}/postgresql" = bsimPostgresql;
    }
    // lib.optionalAttrs needsNativeTools {
      "Ghidra/Features/FileFormats/os/${platform}/lzfse" = lib.getExe lzfse;
    };
    jarLinks = {
      "Ghidra/Framework/Gui/lib/flatlaf-3.5.4.jar" = "${ghidraFlatlaf}/${ghidraFlatlaf.jar}";
      "Ghidra/Framework/Pty/lib/jna-5.14.0.jar" = "${ghidraJna}/${ghidraJna.jar}";
      "Ghidra/Framework/Pty/lib/jna-platform-5.14.0.jar" = "${ghidraJna}/${ghidraJna.platformJar}";
    };
  };
in
builder.mkDerivation (finalAttrs: {
  pname = "ghidra-core";
  inherit version;
  src = ghidraSource.release;
  sourceRoot = ".";
  outputs = [
    "out"
    "doc"
    "sdk"
    "server"
    "extensions"
  ];
  nativeBuildInputs = [
    jdk25
    python315
    unzip
  ]
  ++ lib.optional hostPlatform.isLinux autoPatchelfHook;
  buildInputs = lib.optional hostPlatform.isLinux (lib.getLib stdenv.cc.cc);
  strictDeps = true;
  dontStrip = true;
  buildPhase = ''
    runHook preBuild
    python3 ${./build/patch-release.py} ${distroDirectory} ${./patches}
  ''
  + lib.optionalString needsNativeTools ''
    demangler=${distroDirectory}/GPL/DemanglerGnu
    mkdir -p "$demangler/os/${platform}"
    for tool in demangler_gnu_v2_24 demangler_gnu_v2_41; do
      source="$demangler/src/$tool"
      flags=()
      if [ "$tool" = demangler_gnu_v2_24 ]; then flags+=(-DMAIN_CPLUS_DEM); fi
      "$CC" -O2 -std=gnu17 -DHAVE_STDLIB_H -DHAVE_STRING_H "''${flags[@]}" \
        -I"$source/headers" "$source"/c/*.c -o "$demangler/os/${platform}/$tool"
    done
  ''
  + ''
    runHook postBuild
  '';
  installPhase = ''
    runHook preInstall
    substituteInPlace ${distroDirectory}/support/launch.properties \
      --replace-fail 'JAVA_HOME_OVERRIDE=' 'JAVA_HOME_OVERRIDE=${jdk25.home}'
    substituteInPlace ${distroDirectory}/Ghidra/application.properties \
      --replace-fail 'application.release.name=PUBLIC' 'application.release.name=${releaseName}' \
      --replace-fail 'application.python.supported=3.15, 3.14, 3.13, 3.12, 3.11, 3.10, 3.9' \
        'application.python.supported=${jpype1.pythonModule.pythonVersion}'
    pyDist=${distroDirectory}/Ghidra/Features/PyGhidra/pypkg/dist
    rm "$pyDist"/jpype*.whl "$pyDist"/jpype*.tar.gz
    ln -s ${jpype1.src} "$pyDist/${jpype1.src.name}"
    python3 ${./build/install.py} ${distroDirectory} ${lib.escapeShellArg (builtins.toJSON installConfig)}
    runHook postInstall
  '';
  postFixup = ''
    patchShebangs --build "$out/lib/ghidra/support" "$out/lib/ghidra/ghidraRun"
  '';
  passthru = {
    clientDesktopItems = ghidraBase.desktopItems;
    inherit
      releaseName
      distroPrefix
      platform
      ghidraSource
      ghidraBase
      pythonPackages
      bsimPostgresql
      ;
    inherit (ghidraSource) updateScript release;
    native = ghidraNative;
    jdk = jdk25;
    gradle = gradle_9.override { java = jdk25; };
    installDirectory = "${finalAttrs.finalPackage}/lib/ghidra";
    moduleRoot = "${finalAttrs.finalPackage}/lib/ghidra/Ghidra";
    serverDirectory = "${finalAttrs.finalPackage.server}/lib/ghidra";
    extensionArchive =
      name:
      "${finalAttrs.finalPackage.extensions}/lib/ghidra/Extensions/Ghidra/${distroPrefix}_${name}.zip";
    dependencies = {
      jna = ghidraJna;
      flatlaf = ghidraFlatlaf;
    };
  };
  meta = ghidraBase.meta // {
    description = "Official Ghidra release with Nix integration";
    changelog = "https://redirect.github.com/NationalSecurityAgency/ghidra/releases/tag/Ghidra_${version}_build";
    outputsToInstall = [ "out" ];
    sourceProvenance = with lib.sourceTypes; [
      fromSource
      binaryBytecode
      binaryNativeCode
    ];
  };
})
