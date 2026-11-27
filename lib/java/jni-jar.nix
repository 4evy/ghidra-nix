{ lib }:
/**
  Install a JNI library and embed its fixed-up bytes into a deterministic JAR

  ```nix
  # buildJniJar is supplied by the package call scope
  let
    buildJar = buildJniJar {
      inherit stdenv rcodesign;
      jdk = jdk21;
    };
  in
  buildJar {
    pname = "example-jni";
    version = "1.0";
    inherit src buildPhase;
    nativeLibrary = "libexample.so";
    jarName = "example.jar";
    resourceDirectory = "org/example/linux-x86-64";
  }
  ```

  The caller compiles nativeLibrary and the Java classes in classes/
  nativeLibrary is installed under lib/ using its basename. After stdenv's
  stripping and patching, postFixup signs the Darwin library with rcodesign,
  copies the final bytes into classes/<resourceDirectory>/ and creates
  share/java/<jarName>
  The installed native library remains available for reference scanning

  jarManifest optionally names a build-tree manifest. Caller postFixup runs
  after embedding, for auxiliary archives such as JNA's platform JAR
  Compilation, resource naming and platform support stay caller-specific
  Standard install hooks, fixed-point arguments and overrideAttrs are retained
*/
{
  stdenv,
  jdk,
  rcodesign,
}:
lib.customisation.extendMkDerivation {
  constructDrv = stdenv.mkDerivation;
  extendDrvArgs =
    finalAttrs:
    {
      nativeLibrary,
      jarName,
      resourceDirectory,
      jarManifest ? null,
      nativeBuildInputs ? [ ],
      ...
    }@args:
    {
      inherit
        nativeLibrary
        jarName
        resourceDirectory
        jarManifest
        ;
      nativeBuildInputs = [ jdk ] ++ nativeBuildInputs;
      installPhase =
        args.installPhase or ''
          runHook preInstall
          mkdir -p "$out/lib" "$out/share/java"
          cp -- ${lib.strings.escapeShellArg finalAttrs.nativeLibrary} "$out/lib/"
          runHook postInstall
        '';
      postFixup = ''
        ${lib.strings.optionalString stdenv.hostPlatform.isDarwin ''
          # Sign before embedding, independently of stdenv's output hooks
          ${lib.meta.getExe rcodesign} sign --config-file /dev/null \
            "$out/lib/"${lib.strings.escapeShellArg (baseNameOf finalAttrs.nativeLibrary)}
        ''}
        mkdir -p -- ${lib.strings.escapeShellArg "classes/${finalAttrs.resourceDirectory}"}
        cp -- "$out/lib/"${lib.strings.escapeShellArg (baseNameOf finalAttrs.nativeLibrary)} \
          ${lib.strings.escapeShellArg "classes/${finalAttrs.resourceDirectory}/"}
        jar --create --date=1980-01-01T00:00:02Z \
          ${
            lib.strings.optionalString (
              finalAttrs.jarManifest != null
            ) "--manifest ${lib.strings.escapeShellArg finalAttrs.jarManifest}"
          } \
          --file "$out/share/java/"${lib.strings.escapeShellArg finalAttrs.jarName} -C classes .
        ${args.postFixup or ""}
      '';
    };
}
