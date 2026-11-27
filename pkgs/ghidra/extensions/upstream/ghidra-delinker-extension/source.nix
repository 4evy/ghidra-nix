{ fetchFromGitHub }:
let
  version = "0.9.3";
in
{
  inherit version;
  src = fetchFromGitHub {
    owner = "boricj";
    repo = "ghidra-delinker-extension";
    rev = "v${version}";
    hash = "sha256-7C8hVqYx8Q10SqMoZWicqi5SVNP1BQh33ENxaigDjzM=";
  };
}
