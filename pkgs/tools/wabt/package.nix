{
  wabt,
  fetchFromGitHub,
  openssl,
  nix-update-script,
}:
wabt.overrideAttrs (
  finalAttrs: old: {
    version = "1.0.42";
    src = fetchFromGitHub {
      owner = "WebAssembly";
      repo = "wabt";
      rev = "ff0ef7e0009402740c805a9744c09b05be063e48";
      hash = "sha256-z0y8pCLTpgPc8vkmfuF/bEdjcdcNxSGKlq3RtNzQJlc=";
    };
    buildInputs = (old.buildInputs or [ ]) ++ [ openssl ];
    cmakeFlags = [
      "-DBUILD_TESTS=OFF"
      "-DBUILD_LIBWASM=OFF"
      "-DCMAKE_PROJECT_VERSION=${finalAttrs.version}"
    ];
    doCheck = false;
    passthru = (old.passthru or { }) // {
      inherit openssl;
      binDirectory = "${finalAttrs.finalPackage}/bin";
      sourceArchive = finalAttrs.src;
      sourceRevision = finalAttrs.src.rev;
      updateScript = nix-update-script {
        attrPath = "rea-wabt";
        extraArgs = [
          "--flake"
          "--override-filename"
          "pkgs/tools/wabt/package.nix"
        ];
      };
    };
    meta = old.meta // {
      mainProgram = "wasm2wat";
    };
  }
)
