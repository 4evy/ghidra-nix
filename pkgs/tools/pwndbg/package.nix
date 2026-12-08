{
  lib,
  stdenvNoCC,
  fetchFromGitHub,
  makeWrapper,
  python3,
  gdb,
  nix-update-script,
  withDarwinSigning,
}:
let
  updateScript = nix-update-script {
    attrPath = "rea-pwndbg";
    extraArgs = [
      "--flake"
      "--version=branch"
      "--override-filename"
      "pkgs/tools/pwndbg/package.nix"
    ];
  };
  source = fetchFromGitHub {
    owner = "pwndbg";
    repo = "pwndbg";
    rev = "bf21a38e52733d417f2a2531bacbe45566bb5376";
    hash = "sha256-4f/OxHReY9qKjz7lY+FiSQokRsf5oZ0IzNe7AAngpBY=";
  };

  runtimePython = python3.override (old: {
    self = runtimePython;
    packageOverrides = lib.fixedPoints.composeExtensions (old.packageOverrides or (_: _: { })) (
      final: prev: {
        gdb-pt-dump = final.callPackage ./pt.nix {
          inherit (prev) gdb-pt-dump;
          inherit updateScript;
        };
        capstone6pwndbg = withDarwinSigning (final.callPackage ./caps.nix { inherit updateScript; });
        niche-elf = final.callPackage ./elf.nix { inherit updateScript; };
      }
    );
    passthruFun =
      args:
      (old.passthruFun args)
      // {
        inherit updateScript;
      };
  });
  debugger =
    (gdb.override {
      python3 = runtimePython;
      pythonSupport = true;
    }).overrideAttrs
      (old: {
        passthru = (old.passthru or { }) // {
          inherit updateScript;
          python = runtimePython;
        };
      });
  pythonEnv =
    (runtimePython.withPackages (ps: [
      ps.capstone6pwndbg
      ps.niche-elf
      ps.gdb-pt-dump
      ps.ipython
      ps.psutil
      ps.pwntools
      ps.pycparser
      ps.pyelftools
      ps.pygments
      ps.requests
      ps.rich
      ps.sortedcontainers
      ps.tabulate
      ps.typing-extensions
      ps.unicorn
    ])).overrideAttrs
      (old: {
        passthru = (old.passthru or { }) // {
          inherit updateScript;
          inherit (runtimePython.pkgs) pwntools;
        };
      });
  venvPath = "${pythonEnv}";
in
stdenvNoCC.mkDerivation (finalAttrs: {
  pname = "pwndbg";
  version = "2026.10.28-unstable-2026-12-08";
  src = source;
  dontUnpack = true;
  dontBuild = true;
  nativeBuildInputs = [ makeWrapper ];
  installPhase = ''
    runHook preInstall
    mkdir -p "$out/share"
    ln -s ${finalAttrs.src} "$out/share/pwndbg"
    ln -s ${pythonEnv} "$out/share/pwndbg-env"
    makeWrapper ${lib.meta.getExe debugger} "$out/bin/pwndbg" \
      --set PWNDBG_NO_AUTOUPDATE 1 \
      --set PWNDBG_VENV_PATH ${pythonEnv} \
      --set PYTHONNOUSERSITE 1 \
      --add-flags "-iex 'source ${finalAttrs.passthru.gdbinit}'"
    runHook postInstall
  '';
  passthru = {
    inherit
      venvPath
      pythonEnv
      updateScript
      ;
    gdbinit = "${finalAttrs.src}/gdbinit.py";
    source = finalAttrs.src;
    sourceArchive = finalAttrs.src;
    inherit (runtimePython.pkgs) pwntools unicorn;
    capstone = runtimePython.pkgs.capstone6pwndbg;
    nicheElf = runtimePython.pkgs.niche-elf;
    pt = runtimePython.pkgs.gdb-pt-dump;
    inherit (runtimePython) unicornLibrary;
    gdb = debugger;
    python = runtimePython;
    sourceRevision = finalAttrs.src.rev or null;
  };
  meta = {
    description = "Pinned Pwndbg core-context tools with a matched GDB and Python environment";
    homepage = "https://github.com/pwndbg/pwndbg";
    license = lib.licenses.mit;
    mainProgram = "pwndbg";
    platforms = [
      "x86_64-linux"
      "aarch64-linux"
    ];
    longDescription = ''
      Uses a Nix-managed core-context dependency profile, not upstream's
      mutable uv environment. Optional decomp2dbg, Zig and uv are not included.
    '';
  };
})
