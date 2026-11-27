{ lib }:
/**
  Build an extension against an installed Ghidra without Gradle resolution

  Example:

  ```nix
  # buildGhidraExtension is supplied by the package call scope
  let
    buildExtension = buildGhidraExtension {
      inherit stdenvNoCC ghidra;
      jdk = jdk25;
    };
  in
  buildExtension {
    pname = "ghidra-example";
    version = "1.0";
    inherit src;
    extensionName = "Example";
    extensionFiles = [ "Module.manifest" "data" ];
  }
  ```

  The default build compiles src/main/java, copies src/main/resources when
  present, and creates a timestamp-stable JAR in build/. Use postCompile for
  resource substitutions before archiving, jarFlags for manifest arguments,
  and postBuild for SLEIGH compilation or other non-JAR assets

  extensionName is the installed directory name, jarName defaults to its JAR
  filename. extensionFiles defaults to [ "Module.manifest" ] and lists files
  or directories copied beside lib/. extensionProperties defaults to
  extension.properties. extraJars are copied into lib/, never symlinked

  javaRelease defaults to the JDK major version. javacFlags adds compiler
  arguments. A custom buildPhase must runHook preBuild to initialize the
  classpath shell variable and produce build/${jarName}

  Install hooks receive extensionRoot. passthru exposes ghidra and the relative
  extensionPath. Standard mkDerivation hooks and overrideAttrs remain available
*/
{
  stdenvNoCC,
  jdk,
  ghidra,
}:
lib.customisation.extendMkDerivation {
  constructDrv = stdenvNoCC.mkDerivation;
  extendDrvArgs =
    finalAttrs:
    {
      extensionName,
      extensionFiles ? [ "Module.manifest" ],
      jarName ? "${finalAttrs.extensionName}.jar",
      extensionProperties ? "extension.properties",
      extraJars ? [ ],
      javaRelease ? lib.versions.major jdk.version,
      javacFlags ? [ ],
      jarFlags ? [ ],
      nativeBuildInputs ? [ ],
      meta ? { },
      ...
    }@args:
    {
      inherit
        extensionName
        extensionFiles
        extensionProperties
        extraJars
        javaRelease
        javacFlags
        jarFlags
        jarName
        ;
      nativeBuildInputs = [ jdk ] ++ nativeBuildInputs;
      strictDeps = true;
      dontConfigure = true;
      doCheck = false;
      doInstallCheck = false;
      preBuild = ''
        mkdir -p build/classes
        classpath=
        while IFS= read -r -d $'\0' dependency; do
          classpath="''${classpath:+$classpath:}$dependency"
        done < <(find -L ${
          lib.strings.escapeShellArgs (
            lib.lists.unique [
              "${ghidra.installDirectory}/Ghidra"
              ghidra.moduleRoot
            ]
          )
        } -type f -name '*.jar' -print0 | LC_ALL=C sort -z)
        ${args.preBuild or ""}
      '';
      buildPhase =
        args.buildPhase or ''
          runHook preBuild
          find src/main/java -type f -name '*.java' -print | LC_ALL=C sort > build/sources
          javac -encoding UTF-8 --release ${lib.strings.escapeShellArg (toString finalAttrs.javaRelease)} \
            -classpath "$classpath" ${lib.strings.escapeShellArgs finalAttrs.javacFlags} \
            -d build/classes @build/sources
          if [ -d src/main/resources ]; then
            cp -r src/main/resources/. build/classes/
          fi
          runHook postCompile
          jar --create --date=1980-01-01T00:00:02Z \
            --file ${lib.strings.escapeShellArg "build/${finalAttrs.jarName}"} \
            ${lib.strings.escapeShellArgs finalAttrs.jarFlags} -C build/classes .
          runHook postBuild
        '';
      installPhase =
        args.installPhase or ''
          extensionRoot="$out/"${lib.strings.escapeShellArg finalAttrs.passthru.extensionPath}
          runHook preInstall
          mkdir -p "$extensionRoot/lib"
          cp -L -- ${lib.strings.escapeShellArg "build/${finalAttrs.jarName}"} "$extensionRoot/lib/"
          cp -L -- ${lib.strings.escapeShellArg finalAttrs.extensionProperties} "$extensionRoot/extension.properties"
          ${lib.strings.optionalString (finalAttrs.extensionFiles != [ ]) ''
            cp -rL -- ${lib.strings.escapeShellArgs finalAttrs.extensionFiles} "$extensionRoot/"
          ''}
          ${lib.strings.optionalString (finalAttrs.extraJars != [ ]) ''
            cp -L -- ${lib.strings.escapeShellArgs finalAttrs.extraJars} "$extensionRoot/lib/"
          ''}
          touch "$extensionRoot/.dbDirLock"
          runHook postInstall
        '';
      passthru = (args.passthru or { }) // {
        inherit ghidra jdk;
        inherit (finalAttrs)
          extensionName
          jarName
          extraJars
          javaRelease
          ;
        extensionPath = "lib/ghidra/Ghidra/Extensions/${finalAttrs.extensionName}";
        extensionDirectory = "${finalAttrs.finalPackage}/${finalAttrs.passthru.extensionPath}";
        jar = "${finalAttrs.passthru.extensionDirectory}/lib/${finalAttrs.jarName}";
      };
      meta = {
        inherit (ghidra.meta) platforms;
      }
      // meta;
    };
}
