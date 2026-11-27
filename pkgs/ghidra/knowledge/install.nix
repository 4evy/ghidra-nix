{ lib, callPackage }:
let
  headers = callPackage ./headers.nix { };
  apiProfiles = builtins.attrNames (lib.trivial.importJSON ./api/data/targets.json);
in
{
  inherit headers;
  postFixup = ''
    knowledgeBuild="$NIX_BUILD_TOP/platform-knowledge"
    mkdir -p "$knowledgeBuild/archives" "$knowledgeBuild/home"
    patchShebangs --build "$out/lib/ghidra/support"
    # Keep archive identities distinct when the source or type inventory changes
    knowledgeSeed="$src:${headers}:${./.}:${../patches}"
    runArchiveBuilder() {
      local profile="$1" project="$2"
      shift 2
      JAVA_TOOL_OPTIONS="-Duser.home=$knowledgeBuild/home -Dghidra.nix.platformArchiveSeed=$knowledgeSeed:$profile" \
        "$out/bin/ghidra-analyzeHeadless" "$knowledgeBuild" "$project" "$@"
    }
    runArchiveBuilder directx_64 Knowledge \
      -scriptPath ${./.} \
      -preScript BuildDirectXArchive.java ${headers} "$knowledgeBuild/archives" \
      -deleteProject
    # Headless Ghidra can exit successfully after a script exception
    test -f "$knowledgeBuild/archives/complete"
    for architecture in x86_64 aarch64; do
      archive="$knowledgeBuild/archives/cgs_2016_$architecture.gdt"
      runArchiveBuilder "cgs_2016_$architecture" "Framework-$architecture" \
        -scriptPath ${./.} \
        -import "${headers}/cgs/cgs-$architecture.o" -noanalysis \
        -postScript ImportArchiveDwarf.java \
        -postScript BuildFrameworkArchive.java "${headers}/cgs/functions.json" "$archive" \
        -deleteProject
      test -f "$archive.complete"
    done
    buildApiArchive() {
      local name="$1" artifact="$2" functions="$3" category="$4" types="$5"
      shift 5
      local archive="$knowledgeBuild/archives/$name.gdt"
      runArchiveBuilder "$name" "$name" \
        -scriptPath ${./.} -import "$artifact" -noanalysis "$@" \
        -postScript ImportArchiveDwarf.java \
        -postScript BuildFrameworkArchive.java "$functions" "$archive" "$category" "$types" \
        -deleteProject
      test -f "$archive.complete"
    }
    for architecture in x86 x86_64; do
      bits=32
      if [ "$architecture" = x86_64 ]; then bits=64; fi
      buildApiArchive "windows_$architecture" \
        "${headers}/windows/windows-$architecture.dll" \
        "${headers}/windows/$architecture/functions.json" /Windows \
        "${headers}/windows/$architecture/types.json" \
        -processor "x86:LE:$bits:default" -cspec windows
    done
    buildApiArchive xbox_i686 "${headers}/xbox/xbox-i686.dll" \
      "${headers}/xbox/functions.json" /Xbox \
      "${headers}/xbox/types.json" -processor x86:LE:32:default -cspec windows
    for api in vulkan:Vulkan opengl:OpenGL gles:OpenGLES egl:EGL opencl:OpenCL \
      sdl2:SDL2 sdl3:SDL3 sqlite:SQLite curl:CURL openssl3:OpenSSL3 zlib:zlib zstd:Zstd; do
      name="''${api%:*}"
      category="/''${api#*:}"
      for profile in ${builtins.concatStringsSep " " apiProfiles}; do
        artifact="${headers}/$name/$profile/$name.o"
        compiler=()
        case "$profile" in
          windows-x86) artifact="${headers}/$name/$profile/$name.dll"; compiler=(-processor x86:LE:32:default -cspec windows) ;;
          windows-x86_64) artifact="${headers}/$name/$profile/$name.dll"; compiler=(-processor x86:LE:64:default -cspec windows) ;;
        esac
        buildApiArchive "''${name}_''${profile//-/_}" "$artifact" \
          "${headers}/$name/$profile/functions.json" "$category" \
          "${headers}/$name/$profile/types.json" "''${compiler[@]}"
      done
    done
    knowledgeRoot="$out/lib/ghidra/Ghidra/Features/PlatformKnowledge"
    mkdir -p "$knowledgeRoot/data/typeinfo" "$knowledgeRoot/ghidra_scripts"
    touch "$knowledgeRoot/Module.manifest" "$knowledgeRoot/.dbDirLock"
    cp "$knowledgeBuild/archives/"*.gdt "$knowledgeRoot/data/typeinfo/"
    cp ${./PopulatePlatformKnowledge.java} "$knowledgeRoot/ghidra_scripts/PopulatePlatformKnowledge.java"
    cp ${headers.cgs}/*.h "$knowledgeRoot/data/"
    cp "${headers}/mingw-source.tar.bz2" "$knowledgeRoot/data/"
    mkdir -p "$knowledgeRoot/data/xbox"
    cp ${headers.xbox}/*.json "$knowledgeRoot/data/xbox/"
    cp -r ${headers.xbox}/source "$knowledgeRoot/data/xbox/"
    for api in vulkan opengl gles egl opencl sdl2 sdl3 sqlite curl openssl3 zlib zstd; do
      mkdir -p "$knowledgeRoot/data/$api"
      cp -r "${headers}/$api/licenses" "$knowledgeRoot/data/$api/"
    done
  '';
}
