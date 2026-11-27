{
  lib,
  python3Packages,
  ghidraSource,
  protobuf,
  jpype1,
}:
let
  modulePaths = import ./modules.nix;
  # Keep protoc and the Python runtime paired through Nixpkgs' own compatibility
  # contract instead of using Ghidra's downloaded protobuf wheel
  protobufRuntime = python3Packages.protobuf.override { inherit protobuf; };

  mkPackage =
    {
      pname,
      version,
      modulePath,
      description,
      dependencies ? [ ],
      platforms ? lib.systems.doubles.unix,
      extraAttrs ? { },
    }:
    python3Packages.buildPythonPackage (
      {
        inherit pname version dependencies;
        inherit (ghidraSource) src;
        sourceRoot = "${ghidraSource.src.name}/Ghidra/${modulePath}/src/main/py";
        pyproject = true;
        build-system = [ python3Packages.setuptools ];
        doCheck = false;
        doInstallCheck = false;
        dontUsePythonImportsCheck = true;

        passthru = {
          inherit ghidraSource modulePath;
          inherit (ghidraSource) updateScript;
          ghidraVersion = ghidraSource.version;
        };
        meta = {
          inherit description platforms;
          homepage = "https://github.com/NationalSecurityAgency/ghidra";
          license = lib.licenses.asl20;
        };
      }
      // extraAttrs
    );

  ghidratrace = mkPackage {
    pname = "ghidratrace";
    inherit (ghidraSource) version;
    modulePath = modulePaths.ghidratrace;
    description = "Ghidra's TraceRmi for Python3";
    dependencies = [ protobufRuntime ];
    extraAttrs = {
      nativeBuildInputs = [ protobuf ];
      # generateProtoPy uses src/main/proto as its include root, and its only
      # input is trace-rmi.proto. assemblePyPackage installs both generated
      # Python code and stubs into src/ghidratrace
      preBuild = ''
        protoc \
          --proto_path=../proto \
          --python_out=src/ghidratrace \
          --pyi_out=src/ghidratrace \
          ../proto/trace-rmi.proto
      '';
    };
  };
in
{
  inherit ghidratrace;

  pyghidra = (python3Packages.pyghidra.override { inherit jpype1; }).overridePythonAttrs (
    finalAttrs: old: {
      version = "3.2.0";
      inherit (ghidraSource) src;
      sourceRoot = "${ghidraSource.src.name}/Ghidra/${finalAttrs.passthru.modulePath}/src/main/py";
      dependencies = old.dependencies ++ [ python3Packages.typing-extensions ];
      build-system = old.build-system ++ [ python3Packages.wheel ];
      # Keep the source release's JPype requirement intact
      pythonRelaxDeps = [ ];
      doCheck = false;
      doInstallCheck = false;
      dontUsePythonImportsCheck = true;
      passthru = (old.passthru or { }) // {
        inherit ghidraSource jpype1;
        inherit (ghidraSource) updateScript;
        ghidraVersion = ghidraSource.version;
        modulePath = modulePaths.pyghidra;
      };
    }
  );

  ghidragdb = mkPackage {
    pname = "ghidragdb";
    inherit (ghidraSource) version;
    modulePath = modulePaths.ghidragdb;
    description = "Ghidra's Plugin for gdb";
    dependencies = [ ghidratrace ];
  };

  ghidralldb = mkPackage {
    pname = "ghidralldb";
    inherit (ghidraSource) version;
    modulePath = modulePaths.ghidralldb;
    description = "Ghidra's Plugin for lldb";
    dependencies = [ ghidratrace ];
  };

  ghidradrgn = mkPackage {
    pname = "ghidradrgn";
    inherit (ghidraSource) version;
    modulePath = modulePaths.ghidradrgn;
    description = "Ghidra's Plugin for drgn";
    dependencies = [ ghidratrace ];
    # drgn is Linux-only and is not packaged in the pinned Nixpkgs tree
    # Its interpreter must expose drgn and drgn.cli when importing this agent
    platforms = lib.systems.doubles.linux;
  };
}
