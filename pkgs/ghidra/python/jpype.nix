{
  python3Packages,
  fetchFromGitHub,
  jdk25,
  cmake,
  ninja,
  nix-update-script,
}:
(python3Packages.jpype1.override { openjdk = jdk25; }).overridePythonAttrs (
  finalAttrs: old: {
    version = "1.7.1";
    src = fetchFromGitHub {
      owner = "jpype-project";
      repo = "jpype";
      tag = "v${finalAttrs.version}";
      hash = "sha256-6QKX43XyyBCwOxunQz8lFV1Svh/IXjLtpElbWEx37QQ=";
    };
    build-system = [ python3Packages.scikit-build-core ];
    nativeBuildInputs = old.nativeBuildInputs ++ [
      cmake
      ninja
    ];
    dontUseCmakeConfigure = true;
    preBuild = null;
    pypaBuildFlags = [ "-Ccmake.define.BUILD_TEST_HARNESS=OFF" ];
    doCheck = false;
    doInstallCheck = false;
    dontUsePythonImportsCheck = true;
    passthru = (old.passthru or { }) // {
      updateScript = nix-update-script {
        attrPath = "pyghidra.jpype1";
        extraArgs = [
          "--flake"
          "--version-regex=v(.*)"
          "--override-filename=pkgs/ghidra/python/jpype.nix"
        ];
      };
      jdk = jdk25;
    };
  }
)
