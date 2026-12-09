{
  lib,
  callPackage,
  runCommand,
  llvmPackages,
  python315,
  writeText,
  name,
  headers,
  includes,
  functionPrefixes,
  typePrefixes,
  requiredFunctions,
  requiredTypes,
  clangFlags ? [ ],
  clangFlagsByProfile ? { },
  hosted ? false,
  perTargetHeaders ? false,
  windowsConvention ? "__stdcall",
  excludedFunctions ? [ ],
  excludedTypes ? [ ],
  licenseFiles ? [ ],
  homepage,
  license,
}:
let
  systemFlags = if hosted then callPackage ./sysroots.nix { } else { };
  targetFlags = lib.trivial.pipe ./data/targets.json [
    lib.trivial.importJSON
    (lib.attrsets.mapAttrs (
      profile: _: (systemFlags.${profile} or [ ]) ++ (clangFlagsByProfile.${profile} or [ ])
    ))
    builtins.toJSON
    (writeText "ghidra-${name}-target-flags.json")
  ];
  arguments = [
    "--name=${name}"
    "--windows-convention=${windowsConvention}"
    "--target-flags=${targetFlags}"
  ]
  ++ lib.optional perTargetHeaders "--per-target-headers"
  ++ map (prefix: "--function-prefix=${prefix}") functionPrefixes
  ++ map (prefix: "--type-prefix=${prefix}") typePrefixes
  ++ map (header: "--include=${header}") includes
  ++ map (flag: "--clang-arg=${flag}") clangFlags
  ++ map (function: "--require-function=${function}") requiredFunctions
  ++ map (type: "--require-type=${type}") requiredTypes
  ++ map (function: "--exclude-function=${function}") excludedFunctions
  ++ map (type: "--exclude-type=${type}") excludedTypes;
in
runCommand "ghidra-${name}-headers"
  {
    nativeBuildInputs = [
      llvmPackages.clang-unwrapped
      llvmPackages.lld
    ];
    passthru.source = headers;
    meta = {
      description = "Compiler-derived ${name} API declarations for Ghidra";
      inherit homepage license;
      platforms = lib.platforms.unix;
    };
  }
  ''
    ${python315.interpreter} ${./.}/generate.py ${headers} "$out" ${lib.escapeShellArgs arguments}
    mkdir -p "$out/licenses"
    ${lib.concatMapStringsSep "\n" (
      file: ''cp -r ${lib.escapeShellArg (toString file)} "$out/licenses/"''
    ) licenseFiles}
  ''
