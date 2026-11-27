{
  lib,
  stdenvNoCC,
  jdk25,
  ghidra,
  ghidraNativeaot,
  rea,
}:
let
  jdk = ghidra.jdk or jdk25;
in
stdenvNoCC.mkDerivation (finalAttrs: {
  pname = "rea-ghidra-nativeaot";
  inherit (ghidraNativeaot) version;
  inherit (rea) src;
  nativeBuildInputs = [ jdk ];
  dontConfigure = true;
  doCheck = false;
  doInstallCheck = false;

  buildPhase = ''
    runHook preBuild
    mkdir -p build/classes
    find -L ${ghidra.installDirectory}/Ghidra -name '*.jar' -type f -print \
      | LC_ALL=C sort > build/jars
    classpath="${ghidraNativeaot.jar}"
    while IFS= read -r dependency; do
      classpath="$classpath:$dependency"
    done < build/jars
    find bridge/nativeaot -name '*.java' -type f -print \
      | LC_ALL=C sort > build/sources
    javac -J-Xmx512m -J-XX:ActiveProcessorCount=1 \
      -proc:none -encoding UTF-8 --release 21 \
      -cp "$classpath" -d build/classes @build/sources
    # REA loads one self-contained JAR, reusing the compiled upstream analyzer
    (cd build/classes && jar --extract --file ${ghidraNativeaot.jar})
    cp LICENSE build/classes/LICENSE-rea
    jar --create --file build/rea-ghidra-nativeaot.jar \
      --date=2025-01-01T00:00:00Z -C build/classes .
    runHook postBuild
  '';

  installPhase = ''
    runHook preInstall
    install -Dm644 build/rea-ghidra-nativeaot.jar \
      "$out/share/java/rea-ghidra-nativeaot.jar"
    install -Dm644 LICENSE "$out/share/licenses/rea-ghidra-nativeaot/LICENSE-rea"
    install -Dm644 ${ghidraNativeaot.licenseFile} \
      "$out/share/licenses/rea-ghidra-nativeaot/LICENSE-ghidra-nativeaot"
    runHook postInstall
  '';

  passthru = {
    inherit ghidra ghidraNativeaot rea;
    inherit (rea) updateScript;
    jar = "${finalAttrs.finalPackage}/share/java/rea-ghidra-nativeaot.jar";
  };
  meta = {
    description = "REA metadata bridge with the source-built Ghidra NativeAOT analyzer";
    homepage = "https://github.com/morluto/rea";
    license = lib.licenses.mit;
    inherit (ghidra.meta) platforms;
    longDescription = ''
      REA's protocol facade is separate from the reusable Ghidra extension.
      Its supported runtime lane remains Linux x86-64 with x86-64 ELF or PE
      inputs. Set REA_GHIDRA_NATIVEAOT_JAR only for an explicitly selected
      NativeAOT session, not for ordinary native targets.
    '';
  };
})
