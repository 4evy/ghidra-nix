{
  lib,
  stdenv,
  fetchurl,
  unzip,
  rcodesign,
  jdk21,
  patchelf,
  nix-update-script,
}:
stdenv.mkDerivation (
  finalAttrs:
  let
    sharedLibrary = stdenv.hostPlatform.extensions.sharedLibrary;
    libz3 = "libz3${sharedLibrary}";
    libz3java = "libz3java${sharedLibrary}";
    release = "z3-${finalAttrs.version}";
    fetchAsset =
      platform: hash:
      fetchurl {
        url = "https://github.com/Z3Prover/z3/releases/download/${release}/${release}-${platform}.zip";
        inherit hash;
      };
    assets = {
      linuxX64 = fetchAsset "x64-glibc-2.43" "sha256-+tE5poG4y/W7OibpECOCNbSnpuTf9ZLnbcFTIfEodA4=";
      linuxArm64 = fetchAsset "arm64-glibc-2.38" "sha256-6myrgWDVSdflWPgvOrBGXOKrtdOstTsrhGxEwC8blGE=";
      darwinArm64 = fetchAsset "arm64-osx-13.3" "sha256-7gr8ijFmU887gaautxXWn+kQt2FGXS6fDY1C3i5rxEs=";
    };
    hostAsset =
      {
        x86_64-linux = "linuxX64";
        aarch64-linux = "linuxArm64";
        aarch64-darwin = "darwinArm64";
      }
      .${stdenv.hostPlatform.system};
    runtimePath = lib.makeLibraryPath [
      stdenv.cc.cc
      stdenv.cc.libc
    ];
  in
  {
    pname = "z3";
    version = "5.5.0";
    src = assets.${hostAsset};

    strictDeps = true;
    dontUnpack = true;
    dontConfigure = true;
    dontBuild = true;
    nativeBuildInputs = [ unzip ] ++ lib.optionals stdenv.hostPlatform.isLinux [ patchelf ];

    installPhase = ''
      runHook preInstall
      mkdir -p "$out/lib" "$out/share/java" "$out/share/licenses/z3"
      unzip -p "$src" '*/bin/${libz3}' > "$out/lib/${libz3}"
      unzip -p "$src" '*/bin/${libz3java}' > "$out/lib/${libz3java}"
      chmod +x "$out/lib/"*
      unzip -p "$src" '*/java/com.microsoft.z3.jar' > "$out/share/java/com.microsoft.z3.jar"
      unzip -p "$src" '*/LICENSE.txt' > "$out/share/licenses/z3/LICENSE.txt"
      runHook postInstall
    '';

    # Extension ZIPs copy both libraries, so the JNI library must resolve its sibling
    postFixup =
      if stdenv.hostPlatform.isLinux then
        ''
          patchelf --set-rpath '${runtimePath}' "$out/lib/${libz3}"
          patchelf --set-rpath '$ORIGIN:${runtimePath}' "$out/lib/${libz3java}"
        ''
      else
        ''
          # Upstream already sets the JNI library's @loader_path RPATH
          for library in "$out/lib/"*.dylib; do
            ${lib.getExe rcodesign} sign --config-file /dev/null "$library"
          done
        '';

    passthru = assets // {
      updateScript = nix-update-script {
        attrPath = "ghidra-z3";
        extraArgs = [
          "--flake"
          "--url=https://github.com/Z3Prover/z3"
          "--version-regex=z3-(.*)"
          "--override-filename=pkgs/ghidra/dependencies/z3.nix"
        ]
        ++ map (asset: "--custom-dep=${asset}") (lib.remove hostAsset (builtins.attrNames assets));
      };
      jar = "share/java/com.microsoft.z3.jar";
      nativeDirectory = "lib";
      nativeLibraries = [
        "lib/${libz3}"
        "lib/${libz3java}"
      ];
      deps.jdk = jdk21;
    };

    meta = {
      description = "Z3 theorem prover library and matching Java JNI bindings";
      homepage = "https://github.com/Z3Prover/z3";
      changelog = "https://github.com/Z3Prover/z3/releases/tag/${release}";
      maintainers = with lib.maintainers; [
        thoughtpolice
        numinit
      ];
      license = lib.licenses.mit;
      sourceProvenance = with lib.sourceTypes; [
        binaryBytecode
        binaryNativeCode
      ];
      platforms = [
        "x86_64-linux"
        "aarch64-linux"
        "aarch64-darwin"
      ];
    };
  }
)
