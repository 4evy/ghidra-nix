{
  lib,
  stdenvNoCC,
  fetchurl,
  unzip,
}:
stdenvNoCC.mkDerivation (finalAttrs: {
  pname = "aapt2";
  version = "9.5.3-16666295";

  src = fetchurl {
    url = "https://dl.google.com/android/maven2/com/android/tools/build/aapt2/${finalAttrs.version}/aapt2-${finalAttrs.version}-linux_arm64.jar";
    hash = "sha256-1w5BxNEDvf9s4mIERyOLfiBC3aWD1duP8P+B6ABYsCg=";
  };

  nativeBuildInputs = [ unzip ];
  dontUnpack = true;
  # The upstream loader finds the bundled musl runtime relative to the binary
  dontPatchELF = true;

  installPhase = ''
    runHook preInstall

    libexec="$out/libexec/aapt2"
    mkdir -p "$out/bin" "$libexec" "$out/share/licenses/aapt2"
    unzip -q "$src" aapt2 'lib64/*' -d "$libexec"
    chmod +x "$libexec/aapt2"
    ln -s ../libexec/aapt2/aapt2 "$out/bin/aapt2"
    unzip -p "$src" NOTICE > "$out/share/licenses/aapt2/NOTICE"

    runHook postInstall
  '';

  meta = {
    description = "Android resource compiler for ARM64 Linux";
    homepage = "https://developer.android.com/tools/aapt2";
    license = lib.licenses.asl20;
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
    mainProgram = "aapt2";
    platforms = [ "aarch64-linux" ];
  };
})
