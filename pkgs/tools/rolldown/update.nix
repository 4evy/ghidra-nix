{ callPackage }:
args:
callPackage ../update/npm.nix (
  args
  // {
    npmName = "rolldown";
    npmBinding = "@rolldown/binding";
    repository = "rolldown/rolldown";
    sourceKind = "npmTag";
  }
)
