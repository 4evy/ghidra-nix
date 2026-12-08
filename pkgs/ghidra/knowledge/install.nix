{
  lib,
  callPackage,
  runCommand,
  writeTextDir,
  writeText,
  core,
}:
let
  headers = callPackage ./headers.nix { };
  profiles = builtins.attrNames (lib.trivial.importJSON ./api/data/targets.json);
  apis = {
    vulkan = "Vulkan";
    opengl = "OpenGL";
    gles = "OpenGLES";
    egl = "EGL";
    opencl = "OpenCL";
    sdl2 = "SDL2";
    sdl3 = "SDL3";
    sqlite = "SQLite";
    curl = "CURL";
    openssl3 = "OpenSSL3";
    zlib = "zlib";
    zstd = "Zstd";
  };
  windowsCompiler = bits: [
    "-processor"
    "x86:LE:${bits}:default"
    "-cspec"
    "windows"
  ];
  # A JVM gets one target and one inventory seed. Within it, the script scopes
  # DWARF and export ID streams by archive name; database IDs also use the name
  builder =
    profile: inventory: script:
    let
      # Only compile this group's headless script, not the interactive script
      scripts = writeTextDir (baseNameOf script) (builtins.readFile script);
    in
    ''
      export HOME="$TMPDIR/home"
      mkdir -p "$HOME" "$out"
      export JAVA_TOOL_OPTIONS="-Duser.home=$HOME -Dghidra.nix.platformArchiveSeed=${core.src}:${../patches}:${inventory}:${scripts}:${profile}"
      analyze() {
        ${core.installDirectory}/support/analyzeHeadless "$TMPDIR" Knowledge \
          -scriptPath ${scripts} "$@" -deleteProject
      }
    '';
  archiveInputs.nativeBuildInputs = [ core.jdk ];
  batch =
    profile: compiler: jobs:
    let
      manifest = writeText "ghidra-${profile}-inventory.json" (
        builtins.toJSON (
          builtins.listToAttrs (
            map (
              job:
              # Only the basename is a JSON key; -import retains the input context
              lib.nameValuePair (builtins.unsafeDiscardStringContext (baseNameOf job.input)) (
                removeAttrs job [ "input" ]
              )
            ) jobs
          )
        )
      );
    in
    runCommand "ghidra-archives-${profile}" archiveInputs ''
      ${builder profile manifest ./BuildFrameworkArchive.java}
      analyze -import ${lib.escapeShellArgs (map (job: job.input) jobs)} \
        -noanalysis ${lib.escapeShellArgs compiler} \
        -postScript BuildFrameworkArchive.java ${manifest} "$out"
      # Headless can return success even when an import or script failed
      for name in ${lib.escapeShellArgs (map (job: job.name) jobs)}; do
        test -s "$out/$name.gdt"
        test -f "$out/$name.gdt.complete"
        rm "$out/$name.gdt.complete"
      done
    '';
  apiBatch =
    profile:
    let
      windows = lib.hasPrefix "windows-" profile;
      suffix = if windows then "dll" else "o";
      compiler =
        {
          windows-x86 = windowsCompiler "32";
          windows-x86_64 = windowsCompiler "64";
        }
        .${profile} or [ ];
      jobs = lib.mapAttrsToList (
        api: category:
        let
          dir = "${headers.${api}}/${profile}";
        in
        {
          name = "${api}_${builtins.replaceStrings [ "-" ] [ "_" ] profile}";
          input = "${dir}/${api}.${suffix}";
          functions = "${dir}/functions.json";
          types = "${dir}/types.json";
          category = "/${category}";
        }
      ) apis;
    in
    batch profile compiler jobs;
  cgs =
    arch:
    batch "cgs_2016_${arch}"
      [ ]
      [
        {
          name = "cgs_2016_${arch}";
          input = "${headers}/cgs/cgs-${arch}.o";
          functions = "${headers}/cgs/functions.json";
          category = "/CGSInternal";
        }
      ];
  windows =
    arch: bits:
    batch "windows_${arch}" (windowsCompiler bits) [
      {
        name = "windows_${arch}";
        input = "${headers.windows}/windows-${arch}.dll";
        functions = "${headers.windows}/${arch}/functions.json";
        types = "${headers.windows}/${arch}/types.json";
        category = "/Windows";
      }
    ];
  xbox = batch "xbox_i686" (windowsCompiler "32") [
    {
      name = "xbox_i686";
      input = "${headers.xbox}/xbox-i686.dll";
      functions = "${headers.xbox}/functions.json";
      types = "${headers.xbox}/types.json";
      category = "/Xbox";
    }
  ];
  directx = runCommand "ghidra-archives-directx_64" archiveInputs ''
    ${builder "directx_64" headers ./BuildDirectXArchive.java}
    analyze -preScript BuildDirectXArchive.java ${headers} "$out"
    test -s "$out/directx_64.gdt"
    test -f "$out/complete"
    rm "$out/complete"
  '';
  archives = map apiBatch profiles ++ [
    directx
    (cgs "x86_64")
    (cgs "aarch64")
    (windows "x86" "32")
    (windows "x86_64" "64")
    xbox
  ];
in
runCommand "ghidra-platform-knowledge-${core.version}" { passthru = { inherit headers archives; }; }
  ''
    mkdir -p "$out/data/typeinfo" "$out/ghidra_scripts" "$out/data/xbox"
    touch "$out/Module.manifest" "$out/.dbDirLock"
    for group in ${lib.escapeShellArgs archives}; do
      ln -s "$group/"*.gdt "$out/data/typeinfo/"
    done
    cp ${./PopulatePlatformKnowledge.java} "$out/ghidra_scripts/PopulatePlatformKnowledge.java"
    cp ${headers.cgs}/*.h "$out/data/"
    cp "${headers}/mingw-source.tar.bz2" "$out/data/"
    cp ${headers.xbox}/*.json "$out/data/xbox/"
    cp -r ${headers.xbox}/source "$out/data/xbox/"
    ${lib.concatMapAttrsStringSep "\n" (api: _: ''
      mkdir -p "$out/data/${api}"
      cp -r ${headers.${api}}/licenses "$out/data/${api}/"
    '') apis}
  ''
