{
  cutter,
  python3,
  rizin,
  callPackage,
  nix-update-script,
}:
let
  source = callPackage ./source.nix { };
  base = cutter.override { inherit python3 rizin; };
in
base.overrideAttrs (
  finalAttrs: old: {
    inherit (source) version src;
    postPatch = (old.postPatch or "") + ''
      # Shiboken's modern type table contains structs, not raw type pointers
      substituteInPlace src/plugins/PluginManager.cpp \
        --replace-fail \
          'reinterpret_cast<PyTypeObject **>(SbkCutterBindingsTypeStructs)[SBK_CutterPlugin_IDX]' \
          'Shiboken::Module::get(SbkCutterBindingsTypeStructs[SBK_CutterPlugin_IDX])'
    '';
    preBuild = (old.preBuild or "") + ''
      # Keep embedded Python on the same standard library as its linked runtime
      qtWrapperArgs+=(--set PYTHONHOME "${python3}")
    '';
    passthru = (old.passthru or { }) // {
      inherit python3 rizin;
      sourceArchive = finalAttrs.src;
      sourceRevision = finalAttrs.src.rev or null;
      plugins = old.passthru.plugins // {
        rz-ghidra = old.passthru.plugins.rz-ghidra.override {
          cutter = finalAttrs.finalPackage;
        };
      };
      withPlugins =
        select:
        (old.passthru.withPlugins (_: select finalAttrs.passthru.plugins)).override {
          cutter = finalAttrs.finalPackage;
        };
      updateScript = nix-update-script {
        attrPath = "cutter-compatible";
        extraArgs = [
          "--flake"
          "--override-filename"
          "pkgs/tools/cutter/source.nix"
        ];
      };
    };
  }
)
