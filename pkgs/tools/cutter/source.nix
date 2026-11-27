{ fetchFromGitHub }:
let
  # Keep the locked Nixpkgs source unchanged while making updates repo-local
  version = "2.5.0";
in
{
  inherit version;
  src = fetchFromGitHub {
    owner = "rizinorg";
    repo = "cutter";
    rev = "v${version}";
    hash = "sha256-dnVbtAp7TorPQx4qdK43L2pXMcnWvOYjhRC3MJBrAmM=";
    fetchSubmodules = true;
  };
}
