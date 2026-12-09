{
  pkgs,
  packages ? import ../../../default.nix { inherit pkgs; },
}:
let
  inherit (pkgs) lib;
  inherit (packages) ghidra;
  upstream =
    (pkgs.ghidra-extensions.override {
      inherit ghidra;
      callPackage = pkgs.newScope {
        inherit (ghidra) gradle jdk;
      };
    }).overrideScope
      (
        _final: previous:
        {
          inherit (ghidra) buildGhidraExtension buildGhidraScripts;
        }
        // import ./upstream {
          inherit pkgs ghidra;
          upstream = previous;
        }
      );
  bundled =
    name: description:
    pkgs.runCommand "ghidra-extension-${lib.strings.toLower name}-${ghidra.version}"
      {
        nativeBuildInputs = [ pkgs.unzip ];
        inherit (ghidra) version;
        passthru = {
          inherit ghidra;
          inherit (ghidra) src updateScript;
        };
        meta = {
          inherit (ghidra.meta) homepage license platforms;
          inherit description;
          sourceProvenance = with lib.sourceTypes; [
            binaryBytecode
            binaryNativeCode
          ];
        };
      }
      ''
        root="$out/lib/ghidra/Ghidra/Extensions"
        mkdir -p "$root"
        unzip -q ${lib.strings.escapeShellArg (ghidra.extensionArchive name)} -d "$root"
        touch "$root/${name}/.dbDirLock"
      '';
  kaiju = upstream.kaiju.overrideAttrs (previous: {
    # Use the same Z3 ABI as SymbolicSummaryZ3, and the real host architecture
    buildInputs = [ packages.ghidra-z3 ];
    # The initial analysis set can include uninitialized .bss ranges
    postPatch = (previous.postPatch or "") + ''
      substituteInPlace src/main/java/kaiju/tools/disasm/DisasmImprovementsAnalyzer.java \
        --replace-fail 'this.listing.getUndefinedRanges(set, false, monitor)' \
          'this.listing.getUndefinedRanges(set.intersect(allAddresses), false, monitor)'
    '';
    preBuild =
      lib.strings.replaceStrings
        [
          "${lib.getOutput "java" (builtins.head previous.buildInputs)}/lib/*"
          "${lib.getOutput "java" (builtins.head previous.buildInputs)}"
          "os/linux_x86_64"
        ]
        [
          (lib.strings.escapeShellArgs (
            map (file: "${packages.ghidra-z3}/${file}") packages.ghidra-z3.nativeLibraries
          ))
          "${packages.ghidra-z3}"
          "os/${ghidra.platform}"
        ]
        previous.preBuild;
  });
  firmware = upstream.ghidra-firmware-utils.overrideAttrs (previous: {
    # Upstream compiles host JNI but stages it under x86-only directory names
    postPatch = (previous.postPatch or "") + ''
      substituteInPlace build.gradle \
        --replace-fail '"os/mac_x86_64"' '"os/${ghidra.platform}"' \
        --replace-fail '"os/linux_x86_64"' '"os/${ghidra.platform}"'
      substituteInPlace \
        src/main/java/firmware/cbfs/CBFSFileSystem.java \
        src/main/java/firmware/uefi_fv/UEFIFirmwareVolumeHeader.java \
        --replace-fail 'monitor.checkCanceled()' 'monitor.checkCancelled()'
    '';
  });
  # Use a release ZIP only when it matches the selected Ghidra API
  external = {
    inherit (upstream)
      findcrypt
      ghidralib
      ghidra-delinker-extension
      ghidra-golanganalyzerextension
      ghidraninja-ghidra-scripts
      lightkeeper
      ret-sync
      reva
      ;
    inherit kaiju;
    ghidra-firmware-utils = firmware;
    allegrex = packages.ghidra-allegrex;
    gamecube = packages.ghidra-gamecube-loader;
    nativeaot = packages.ghidra-nativeaot;
    ghidra-mcp = packages.ghidra-mcp-extension;
  };
  bundledExtensions = {
    bsim-elastic = bundled "BSimElasticPlugin" "Elasticsearch-backed BSim database support";
    jython =
      (bundled "Jython" "Jython 2.x GhidraScript engine and interpreter").overrideAttrs
        (previous: {
          buildCommand = previous.buildCommand + ''
            ln -sfn ${ghidra.dependencies.jython}/${ghidra.dependencies.jython.jar} \
              "$root/Jython/lib/jython-standalone-2.7.4.jar"
          '';
        });
    lisa = bundled "Lisa" "LiSA abstract interpretation engine";
    machinelearning = bundled "MachineLearning" "Machine-learning function discovery";
    sample = bundled "sample" "Ghidra extension development examples";
    sample-table = bundled "SampleTablePlugin" "Ghidra table plugin development example";
    sleighdevtools =
      (bundled "SleighDevTools" "Sleigh language development and external disassembler tools")
      .overrideAttrs
        (previous: {
          buildCommand = previous.buildCommand + ''
            # These developer tools require Python 3, including child processes
            toolRoot="$out/lib/ghidra/Ghidra/Extensions/SleighDevTools/pcodetest"
            # The release zip includes the modules but omits their entry point
            install -m755 ${ghidra.src}/Ghidra/Extensions/SleighDevTools/pcodetest/build "$toolRoot/build"
            substituteInPlace "$toolRoot/build" \
              --replace-fail '#!/usr/bin/python3' '#!${pkgs.python315.interpreter}'
            substituteInPlace "$toolRoot/pcodetest.py" \
              --replace-fail "['python3', tpp_py" "['${pkgs.python315.interpreter}', tpp_py"
          '';
        });
    symbolic-summary-z3 = (bundled "SymbolicSummaryZ3" "Z3-backed symbolic summaries").overrideAttrs (
      previous:
      let
        z3 = ghidra.dependencies.z3;
      in
      {
        buildCommand = previous.buildCommand + ''
          module="$root/SymbolicSummaryZ3"
          ln -sfn ${z3}/${z3.jar} "$module/lib/com.microsoft.z3.jar"
          rm -r "$module/os"
          mkdir -p "$module/os/${ghidra.platform}"
          ln -s ${lib.escapeShellArgs (map (file: "${z3}/${file}") z3.nativeLibraries)} \
            "$module/os/${ghidra.platform}/"
        '';
      }
    );
  };
  # Ghidra ships the bridge source but not a built GNU disassembler
  nativeExtensions = lib.attrsets.optionalAttrs pkgs.stdenv.hostPlatform.isLinux {
    gnudisassembler = pkgs.callPackage ./gnudisassembler.nix { inherit ghidra; };
  };
  # wasm 2.4.0 is marked broken in pinned Nixpkgs for Ghidra >=12.1.4
  # bundle_examples has no extension.properties or Module.manifest
  # Eclipse GhidraDev/GhidraSleighEditor and IDAPro are not Ghidra modules
  # GnuDisassembler is marked broken on Darwin and is deliberately omitted
in
lib.attrsets.mapAttrs
  (
    _: extension:
    extension.overrideAttrs (
      finalAttrs: previous: {
        passthru = (previous.passthru or { }) // {
          inherit ghidra;
          moduleRoot = "${finalAttrs.finalPackage}/lib/ghidra/Ghidra";
        };
      }
    )
  )
  (
    lib.attrsets.filterAttrs (
      _: extension:
      lib.meta.availableOn pkgs.stdenv.hostPlatform extension && !(extension.meta.broken or false)
    ) (external // bundledExtensions // nativeExtensions)
  )
