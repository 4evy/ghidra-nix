{
  lib,
  stageSourceTrees,
  deps,
  librarySources,
}:
let
  libraries = builtins.attrNames librarySources;
in
{
  # Stage before patchPhase so patches can target library subprojects directly
  postUnpack = ''
    pushd "$sourceRoot"
    ${stageSourceTrees (
      map (name: {
        source = librarySources.${name};
        destination = "subprojects/${name}";
      }) libraries
      ++ [
        {
          source = deps.sources.gvdb;
          destination = "subprojects/glib/subprojects/gvdb";
        }
        {
          source = deps.sources.publicsuffix;
          destination = "subprojects/libpsl/list";
        }
      ]
    )}

    # Compatibility builds configure gum and core as standalone projects
    for project in gum core; do
      cp subprojects/frida-$project/subprojects/*.wrap subprojects/
      for library in ${lib.strings.escapeShellArgs libraries}; do
        ln -s ../../$library subprojects/frida-$project/subprojects/$library
      done
    done
    for project in frida-gum efni idun; do
      ln -s ../../$project subprojects/frida-core/subprojects/$project
    done
    popd
  '';
}
