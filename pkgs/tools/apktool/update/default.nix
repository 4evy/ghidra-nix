{
  lib,
  writeShellApplication,
  nix-update-script,
  nix,
  python315,
  gradle_9,
  jdk17,
}:
rec {
  dependencyRecorder = writeShellApplication {
    name = "record-apktool-dependencies";
    runtimeInputs = [
      nix
      python315
      (gradle_9.override { java = jdk17; })
    ];
    text = ''
      # Keep the recorder and its Gradle template together in the store
      ${python315.interpreter} ${./.}/record.py
    '';
    passthru = { inherit updateScript; };
  };
  updateScript = lib.meta.getExe (writeShellApplication {
    name = "update-apktool";
    runtimeInputs = [
      nix
      python315
    ];
    text = ''
      ${
        lib.strings.escapeShellArgs (nix-update-script {
          attrPath = "apktool-source";
          extraArgs = [
            "--flake"
            "--src-only"
          ];
        })
      } "$@"
      ${python315.interpreter} ${./sync.py} ${builtins.head (nix-update-script { })}
    '';
  });
}
