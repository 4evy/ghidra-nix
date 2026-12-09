{
  lib,
  python3Packages,
  ghidraSource,
  jpype1,
  wheelFiles,
}:
let
  modulePaths = import ./modules.nix;
  mkPackage =
    {
      pname,
      version ? ghidraSource.version,
      description,
      dependencies,
      platforms ? lib.platforms.unix,
      passthru ? { },
    }:
    python3Packages.buildPythonPackage {
      inherit pname version dependencies;
      format = "wheel";
      src = "${wheelFiles}/${pname}-${version}-py3-none-any.whl";
      doCheck = false;
      passthru = {
        inherit ghidraSource;
        inherit (ghidraSource) updateScript;
        ghidraVersion = ghidraSource.version;
        modulePath = modulePaths.${pname};
      }
      // passthru;
      meta = {
        inherit description platforms;
        homepage = "https://ghidra-sre.org/";
        license = lib.licenses.asl20;
        sourceProvenance = [ lib.sourceTypes.binaryBytecode ];
      }
      // lib.optionalAttrs (pname == "pyghidra") { mainProgram = "pyghidra"; };
    };
  ghidratrace = mkPackage {
    pname = "ghidratrace";
    description = "Ghidra's TraceRmi for Python 3";
    dependencies = [ python3Packages.protobuf ];
  };
in
{
  inherit ghidratrace;

  pyghidra = mkPackage {
    pname = "pyghidra";
    version = "3.2.0";
    description = "Native CPython for Ghidra";
    dependencies = [
      jpype1
      python3Packages.packaging
      python3Packages.typing-extensions
    ];
    passthru = { inherit jpype1; };
  };

  ghidragdb = mkPackage {
    pname = "ghidragdb";
    description = "Ghidra's plugin for GDB";
    dependencies = [ ghidratrace ];
  };

  ghidralldb = mkPackage {
    pname = "ghidralldb";
    description = "Ghidra's plugin for LLDB";
    dependencies = [ ghidratrace ];
  };

  ghidradrgn = mkPackage {
    pname = "ghidradrgn";
    description = "Ghidra's plugin for drgn";
    dependencies = [ ghidratrace ];
    # Its interpreter must expose drgn and drgn.cli when importing this agent
    platforms = lib.platforms.linux;
  };
}
