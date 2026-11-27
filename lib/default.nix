{ lib }:
# Pure helpers take lib only, with build dependencies supplied by their callers
{
  buildGhidraExtension = import ./ghidra/extension.nix { inherit lib; };
  buildRustNodeAddon = import ./rust/node-addon.nix { inherit lib; };
  buildJniJar = import ./java/jni-jar.nix { inherit lib; };
  stageSourceTrees = import ./sources/stage.nix { inherit lib; };
}
