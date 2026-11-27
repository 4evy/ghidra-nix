{
  lib,
  stdenvNoCC,
  makeWrapper,
  ghidra,
  extensions,
}:
let
  # Drop launcher wrappers before setting the combined installation's roots
  unwrap = package: if package ? ghidra then unwrap package.ghidra else package;
  client = unwrap ghidra;
in
stdenvNoCC.mkDerivation (finalAttrs: {
  pname = "rea-ghidra";
  inherit (ghidra) version;
  dontUnpack = true;
  dontBuild = true;
  nativeBuildInputs = [ makeWrapper ];
  installPhase = ''
    runHook preInstall
    root="$out/lib/ghidra"
    mkdir -p "$root" "$out/bin"
    cp -rs --no-preserve=mode ${client.installDirectory}/. "$root/"
    chmod u+w "$root/Ghidra"
    mkdir -p "$root/Ghidra/Extensions"
    chmod u+w "$root/Ghidra/Extensions"
    # REA fingerprints Allegrex as regular files inside GHIDRA_INSTALL_DIR
    # Keep base files shared, but materialize the selected extension trees
    for extension in ${
      lib.strings.escapeShellArgs (
        map (extension: extension.moduleRoot) finalAttrs.passthru.selectedExtensions
      )
    }; do
      for module in "$extension/Extensions/"*; do
        cp -rL --no-preserve=mode "$module" "$root/Ghidra/Extensions/"
      done
    done
    # The base JARs resolve to the original installation, so only add extensions
    # as a module root instead of discovering the shared base modules twice
    modules="$out/lib/modules/Ghidra"
    mkdir -p "$modules"
    ln -s "$root/Ghidra/Extensions" "$modules/Extensions"
    for command in ${client}/bin/*; do
      makeWrapper "$command" "$out/bin/''${command##*/}" \
        --set NIX_GHIDRAHOME "$modules" \
        --set GHIDRA_INSTALL_DIR "$root"
    done
    ln -s ${ghidra}/share "$out/share"
    runHook postInstall
  '';
  passthru = (ghidra.passthru or { }) // {
    inherit ghidra extensions;
    selectedExtensions = lib.lists.unique (
      (ghidra.selectedExtensions or [ ]) ++ finalAttrs.passthru.extensions
    );
    withExtensions =
      select:
      finalAttrs.finalPackage.overrideAttrs (previous: {
        passthru = previous.passthru // {
          extensions = previous.passthru.extensions ++ select client.extensionSet;
        };
      });
    inherit (ghidra) jdk;
    inherit (ghidra) updateScript;
    installDirectory = "${finalAttrs.finalPackage}/lib/ghidra";
    moduleRoot = "${finalAttrs.finalPackage}/lib/modules/Ghidra";
  };
  meta = ghidra.meta // {
    description = "Ghidra with selected extensions visible to REA installation discovery";
  };
})
