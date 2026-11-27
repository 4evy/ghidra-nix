{
  lib,
  jdk25,
  protobuf,
  previousPatches,
  releaseName,
  dependencyPatch,
}:
{
  patches =
    map (
      patch:
      if baseNameOf (toString patch) == "0002-Load-nix-extensions.patch" then
        ../patches/0002-Append-Nix-module-root.patch
      else
        patch
    ) previousPatches
    ++ [
      ../patches/0005-Add-workerless-Sleigh-grammar-generation.patch
      ../patches/0006-Stage-resolved-server-runtime.patch
      ../patches/0007-Assemble-host-native-components.patch
      ../patches/0008-Include-local-runtime-dependencies.patch
      ../patches/0009-Include-shared-BSim-logging-resources.patch
      ../patches/0010-Preserve-Windows-DWARF-calling-conventions.patch
      ../patches/0011-Use-managed-Python-for-PyGhidra.patch
      ../patches/0012-Seed-platform-archive-metadata.patch
    ];
  postPatch = ''
    substituteInPlace Ghidra/application.properties \
      --replace-fail 'application.release.name=DEV' 'application.release.name=${releaseName}'
    echo "application.build.date=$(cat COMMIT_DATE)" >> Ghidra/application.properties
    echo "application.build.date.short=$(cat COMMIT_DATE_SHORT)" >> Ghidra/application.properties
    echo "application.revision.ghidra=$(cat COMMIT)" >> Ghidra/application.properties
    # Keep generated Java classes and their runtime on the same Protobuf release
    substituteInPlace gradle.properties \
      --replace-fail 'ghidra.protobuf.java.version=4.31.0' 'ghidra.protobuf.java.version=4.${protobuf.version}'
    substituteInPlace Ghidra/Debug/ProposedUtils/Module.manifest \
      --replace-fail 'protobuf-java-4.31.0.jar' 'protobuf-java-4.${protobuf.version}.jar'
    ${dependencyPatch}
    # LLIO is Windows-only. Unix packages use HFSExplorer's Java implementation
    rm -r GPL/DMG/data/os/win_x86_32 GPL/DMG/data/os/win_x86_64
    ${lib.strings.concatMapStringsSep "\n"
      (module: ''
        cat >> Ghidra/Debug/Debugger-${module}/build.gradle <<'EOF'
        protobuf {
          protoc {
            path = '${protobuf}/bin/protoc'
          }
        }
        EOF
      '')
      [
        "isf"
        "rmi-trace"
      ]
    }
    # The native compiler tools are independent Nix derivations, not Gradle
    # targets. Module assembly still includes their expected runtime paths
    substituteInPlace Ghidra/Features/Decompiler/build.gradle \
      --replace-fail 'apply from: "buildNatives.gradle"' ""
    # Native assemble builds every declared architecture. Select the Java JAR
    # and the platform-specific native rule instead, as in PR #525313
    substituteInPlace gradle/distributableGhidraModule.gradle \
      --replace-fail 'dependsOn assemble' "dependsOn ((plugins.hasPlugin('cpp') || plugins.hasPlugin('c')) ? jar : assemble)" \
      --replace-fail 't.dependsOn this.assemble' 't.dependsOn "''${project.path}:buildNatives_''${platform.name}"'
    substituteInPlace Ghidra/RuntimeScripts/support/launch.properties \
      --replace-fail 'JAVA_HOME_OVERRIDE=' 'JAVA_HOME_OVERRIDE=${jdk25.home}'
  '';
}
