{
  lib,
  stdenv,
  desktopToDarwinBundle,
  symlinkJoin,
  lndir,
  makeBinaryWrapper,
  ghidra,
  extensions,
}:
f:
symlinkJoin (finalAttrs: {
  name = "ghidra-with-extensions-${ghidra.version}";
  inherit (ghidra) version;
  paths = f extensions;
  nativeBuildInputs = [
    makeBinaryWrapper
  ]
  ++ lib.lists.optional stdenv.hostPlatform.isDarwin desktopToDarwinBundle;
  postBuild = ''
    root="$out/lib/ghidra/Ghidra"
    mkdir -p "$root" "$out/bin" "$out/share"
    touch "$root/.dbDirLock"
    # Extensions can supply share/java and licenses, so merge the client data
    # instead of nesting its share directory and losing desktop integration
    ${lndir}/bin/lndir -silent ${ghidra}/share "$out/share"
    # NIX_GHIDRAHOME is an additional module root, not a second copy of the
    # client tree. All launchers must see the same extensions
    for command in ${ghidra}/bin/*; do
      name="''${command##*/}"
      makeWrapper "$command" "$out/bin/$name" \
        --set NIX_GHIDRAHOME "$root" \
        --set GHIDRA_INSTALL_DIR "${ghidra.installDirectory}"
    done
  ''
  + lib.strings.optionalString stdenv.hostPlatform.isDarwin ''
    convertDesktopFiles "$out"
  '';
  passthru = (ghidra.passthru or { }) // {
    inherit ghidra;
    inherit (ghidra) updateScript installDirectory;
    selectedExtensions = f extensions;
    withExtensions =
      next:
      ghidra.withExtensions (
        catalog: lib.lists.unique (finalAttrs.passthru.selectedExtensions ++ next catalog)
      );
    moduleRoot = "${finalAttrs.finalPackage}/lib/ghidra/Ghidra";
  };
  inherit (ghidra) meta;
})
