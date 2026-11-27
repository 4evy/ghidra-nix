{
  python315,
  writeText,
  ghidraNative,
  ghidraBsimPostgresql,
  platform,
  distroPrefix,
  installDependencies,
}:
let
  configuration = writeText "ghidra-install.json" (
    builtins.toJSON {
      inherit distroPrefix;
      nativeLinks = {
        "Ghidra/Features/Decompiler/os/${platform}/decompile" = ghidraNative.decompiler;
        "Ghidra/Features/Decompiler/os/${platform}/sleigh" = ghidraNative.sleighCompiler;
        "Ghidra/Features/BSim/os/${platform}/postgresql" =
          ghidraBsimPostgresql.postgresql.withPackages
            (_: [ ghidraBsimPostgresql ]);
      };
      dependencies = installDependencies;
    }
  );
in
''
  runHook preInstall
  ${python315.interpreter} ${./install.py} ${configuration}
  runHook postInstall
''
