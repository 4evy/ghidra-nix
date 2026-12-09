{ callPackage }:
callPackage ../update/npm.nix {
  attrPath = "openpgp-source";
  npmName = "openpgp";
  repository = "openpgpjs/openpgpjs";
  filename = "pkgs/tools/openpgp/package.nix";
  sourceKind = "npmRelease";
  lockedDependencies = {
    eckey-utils = { };
    rollup = {
      attrPath = "openpgp-source.rollupBinding";
      filename = "pkgs/tools/openpgp/rollup.nix";
    };
    argon2id = {
      attrPath = "openpgp-source.argon2Wasm";
      filename = "pkgs/tools/openpgp/argon2id.nix";
    };
  };
}
