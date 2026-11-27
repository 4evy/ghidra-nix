{
  lib,
  stdenvNoCC,
  makeBinaryWrapper,
  jre,
  ghidra,
}:
stdenvNoCC.mkDerivation (finalAttrs: {
  pname = "ghidra-server";
  inherit (ghidra) version;
  dontUnpack = true;
  nativeBuildInputs = [ makeBinaryWrapper ];
  installPhase = ''
    runHook preInstall
    root="$out/lib/ghidra"
    source=${ghidra.serverDirectory}
    mkdir -p "$out/lib" "$out/bin"
    cp -r "$source" "$root"
    classpath=""
    while IFS= read -r entry; do
      case "$entry" in
        wrapper.java.classpath.*=*)
          relative="''${entry#*=}"
          relative="''${relative#\$\{ghidra_home\}/}"
          classpath="$classpath''${classpath:+:}$root/$relative"
          ;;
      esac
    done < "$source/Ghidra/Features/GhidraServer/data/classpath.frag"
    test -n "$classpath"
    # The standalone server discovers its own tree and has no client extensions
    makeWrapper ${lib.meta.getExe jre} "$out/bin/ghidra-server" \
      --unset NIX_GHIDRAHOME \
      --add-flags "-Djava.net.preferIPv4Stack=true" \
      --add-flags "-DApplicationRollingFileAppender.maxBackupIndex=10" \
      --add-flags '-Dghidra.tls.server.protocols=TLSv1.2;TLSv1.3' \
      --add-flags '-Djdk.tls.server.cipherSuites=TLS_DHE_RSA_WITH_AES_256_GCM_SHA384,TLS_ECDHE_RSA_WITH_AES_256_GCM_SHA384,TLS_ECDHE_ECDSA_WITH_AES_256_GCM_SHA384,TLS_AES_256_GCM_SHA384' \
      --add-flags "-Ddb.buffers.DataBuffer.compressedOutput=true" \
      --add-flags "-cp $classpath ghidra.server.remote.GhidraServer"
    makeWrapper ${lib.meta.getExe jre} "$out/bin/ghidra-server-admin" \
      --unset NIX_GHIDRAHOME \
      --add-flags "-Djava.awt.headless=true" \
      --add-flags "-Djava.system.class.loader=ghidra.GhidraClassLoader" \
      --add-flags "-DUserAdmin.invocation=ghidra-server-admin" \
      --add-flags "-cp $classpath ghidra.Ghidra ghidra.server.ServerAdmin"
    runHook postInstall
  '';
  passthru = {
    inherit ghidra jre;
    inherit (ghidra) updateScript;
    installDirectory = "${finalAttrs.finalPackage}/lib/ghidra";
  };
  meta = {
    description = "Ghidra repository server without a bundled service manager";
    inherit (ghidra.meta) homepage license platforms;
    mainProgram = "ghidra-server";
  };
})
