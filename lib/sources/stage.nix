{ lib }:
/**
  Merge fetched source trees into writable build directories, in list order

  ```nix
  stageSourceTrees [
    { source = glibSource; destination = "subprojects/glib"; }
    { source = gvdbSource; destination = "subprojects/glib/subprojects/gvdb"; }
  ]
  ```

  Each entry copies source's contents, including dotfiles, into destination
  Paths are shell-escaped. Destinations are relative to the current build
  directory, so postUnpack callers must first change into their sourceRoot

  Copies preserve timestamps, executable bits and symlinks, but never share
  hardlinks with the store. Owner write permission is added after each merge
  Existing unrelated files remain in place. Later trees can overlay earlier ones,
  which supports archives with separately fetched nested submodules. The
  destination must not traverse symlinks

  Returns a shell fragment for a build phase, not a merged store derivation
  Prefer stdenv's srcs/unpackFile for independent top-level source archives
*/
trees:
lib.strings.concatMapStringsSep "\n" (
  { source, destination }:
  ''
    if [[ "$(realpath -m -- ${lib.strings.escapeShellArg destination})" != "$(realpath -ms -- ${lib.strings.escapeShellArg destination})" ]]; then
      printf 'Cannot stage a source tree through a symlink: %s\n' ${lib.strings.escapeShellArg destination} >&2
      exit 1
    fi
    mkdir -p -- ${lib.strings.escapeShellArg destination}
    cp -rT --remove-destination --preserve=mode,timestamps --reflink=auto -- ${lib.strings.escapeShellArg "${source}/."} ${lib.strings.escapeShellArg destination}
    chmod -R u+w -- ${lib.strings.escapeShellArg destination}
  ''
) trees
