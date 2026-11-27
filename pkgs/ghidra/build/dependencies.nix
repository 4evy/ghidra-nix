{
  lib,
  fetchurl,
  python3,
  ghidraZ3,
  ghidraJna,
  ghidraFlatlaf,
  ghidraJython,
  pythonWheels,
  platform,
  mitmCache,
}:
let
  commonsIoJar = fetchurl {
    url = "https://repo.maven.apache.org/maven2/commons-io/commons-io/2.22.0/commons-io-2.22.0.jar";
    hash = "sha256-K5p7H3JvuGIW29LIMh6r4CIdvVsb6BwY4ctTgRsQR1g=";
  };
  lock = import ../deps.nix;
  # Direct downloads retain their decoded names rather than Maven's layout
  downloadPaths =
    lib.attrsets.mapAttrsToListRecursive
      (
        path: _hash:
        let
          base = builtins.elemAt path 0;
          file = "${builtins.elemAt path 1}.${builtins.elemAt path 2}";
        in
        {
          cachePath = "${lib.strings.replaceStrings [ "://" ] [ "/" ] base}/${file}";
          name = lib.strings.replaceStrings [ "%20" ] [ " " ] (baseNameOf file);
        }
      )
      (
        lib.attrsets.filterAttrs (
          base: _: lib.strings.hasPrefix "https://" base && !(lib.strings.hasInfix "maven" base)
        ) lock
      );
  # One record supplies Gradle declarations, manifests, staging, and runtime links
  jars = [
    {
      source = "${ghidraJna}/${ghidraJna.jar}";
      name = "jna-${ghidraJna.version}.jar";
      module = "Framework/Pty";
      declaration = ''"net.java.dev.jna:jna:5.14.0"'';
      upstreamName = "jna-5.14.0.jar";
      link = true;
    }
    {
      source = "${ghidraJna}/${ghidraJna.platformJar}";
      name = "jna-platform-${ghidraJna.version}.jar";
      module = "Framework/Pty";
      declaration = ''"net.java.dev.jna:jna-platform:5.14.0"'';
      upstreamName = "jna-platform-5.14.0.jar";
      link = true;
    }
    {
      source = "${ghidraFlatlaf}/${ghidraFlatlaf.jar}";
      name = "flatlaf-${ghidraFlatlaf.version}.jar";
      module = "Framework/Gui";
      declaration = "'com.formdev:flatlaf:3.5.4'";
      upstreamName = "flatlaf-3.5.4.jar";
      link = true;
    }
    {
      source = "${ghidraJython}/${ghidraJython.jar}";
      name = baseNameOf ghidraJython.jar;
      module = "Extensions/Jython";
      declaration = ''"org.python:jython-standalone:2.7.4"'';
      upstreamName = "jython-standalone-2.7.4.jar";
      link = false;
    }
    {
      source = "${ghidraZ3}/${ghidraZ3.jar}";
      name = "com.microsoft.z3.jar";
      module = "Extensions/SymbolicSummaryZ3";
      declaration = ''":com.microsoft.z3:"'';
      link = false;
    }
  ];
  wheelProjects = pythonWheels.modulePaths;
in
{
  inherit lock;
  postPatch = ''
    # Native JPype and protobuf wheels support only their build interpreter
    substituteInPlace Ghidra/application.properties \
      --replace-fail 'application.python.supported=3.15, 3.14, 3.13, 3.12, 3.11, 3.10, 3.9' \
        'application.python.supported=${python3.pythonVersion}'
    substituteInPlace gradle/support/fetchDependencies.gradle \
      --replace-fail "dependencies { classpath 'commons-io:commons-io:2.21.0' }" \
        "dependencies { classpath files('${commonsIoJar}') }"
    ${lib.strings.concatMapStringsSep "\n" (jar: ''
      substituteInPlace Ghidra/${jar.module}/build.gradle \
        --replace-fail ${lib.strings.escapeShellArg jar.declaration} \
          ${lib.strings.escapeShellArg ''files(rootProject.file("dependencies/flatRepo/${jar.name}"))''}
      ${lib.strings.optionalString (jar ? upstreamName) ''
        substituteInPlace Ghidra/${jar.module}/Module.manifest \
          --replace-fail ${lib.strings.escapeShellArg "lib/${jar.upstreamName}"} \
            ${lib.strings.escapeShellArg "lib/${jar.name}"}
      ''}
    '') jars}
    # Replace download/copy declarations, not just the final installed files
    ${python3.interpreter} ${./dependencies/patch.py} ${./dependencies/filter.gradle}
  '';
  preBuild = ''
    export JAVA_TOOL_OPTIONS="''${JAVA_TOOL_OPTIONS:+$JAVA_TOOL_OPTIONS }-Duser.home=$NIX_BUILD_TOP/home"
    mkdir -p "$NIX_BUILD_TOP/home" dependencies/downloads
    if [ -z "''${IN_GRADLE_UPDATE_DEPS-}" ]; then
      ${lib.strings.concatMapStringsSep "\n" (dep: ''
        ln -s ${lib.strings.escapeShellArg "${mitmCache}/${dep.cachePath}"} ${lib.strings.escapeShellArg "dependencies/downloads/${dep.name}"}
      '') downloadPaths}
      substituteInPlace build.gradle \
        --replace-fail 'mavenCentral()' 'maven { url = uri("file://${mitmCache}/https/repo.maven.apache.org/maven2") }'
    fi
    mkdir -p dependencies/flatRepo dependencies/SymbolicSummaryZ3/os/${platform}
    ${lib.strings.concatMapStringsSep "\n" (jar: ''
      cp ${lib.strings.escapeShellArg jar.source} dependencies/flatRepo/${jar.name}
    '') jars}
    cp ${
      lib.strings.escapeShellArgs (map (file: "${ghidraZ3}/${file}") ghidraZ3.nativeLibraries)
    } dependencies/SymbolicSummaryZ3/os/${platform}/
    ${lib.strings.concatMapAttrsStringSep "\n" (name: _module: ''
      mkdir -p dependencies/${name}
      cp ${pythonWheels.directories.${name}}/*.whl dependencies/${name}/
    '') wheelProjects}
    # Register the source-built wheels with Gradle's distribution and license scan
    ${python3.interpreter} ${./dependencies/wheels.py} \
      ${lib.strings.escapeShellArg (builtins.toJSON wheelProjects)} ${../python/licenses.json}
    gradle -I gradle/support/fetchDependencies.gradle
  '';
  install = {
    # Retain the closures of native libraries compressed inside JARs and wheels
    jarLinks = builtins.listToAttrs (
      map (jar: lib.attrsets.nameValuePair "Ghidra/${jar.module}/lib/${jar.name}" jar.source) (
        builtins.filter (jar: jar.link) jars
      )
    );
    wheelDirectories = lib.attrsets.mapAttrs' (
      name: module:
      lib.attrsets.nameValuePair "Ghidra/${module}/pypkg/dist" pythonWheels.directories.${name}
    ) wheelProjects;
    extensionInputs = map toString [
      ghidraZ3
      ghidraJython
    ];
  };
}
