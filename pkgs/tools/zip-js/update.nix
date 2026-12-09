{ callPackage }:
callPackage ../update/npm.nix {
  attrPath = "zip-js";
  npmName = "@zip.js/zip.js";
  repository = "gildas-lormeau/zip.js";
  filename = "pkgs/tools/zip-js/package.nix";
  sourceKind = "npmRelease";
  lockedDependencies.rollup = {
    attrPath = "zip-js.rollupBinding";
    filename = "pkgs/tools/zip-js/rollup.nix";
  };
}
