{ fetchFromGitHub }:
let
  version = "1.5.0";
in
{
  inherit version;
  src = fetchFromGitHub {
    owner = "WorksButNotTested";
    repo = "lightkeeper";
    rev = version;
    hash = "sha256-iwQA31FUr9pVnqyG29k455024R5uPfIMmN7EY3XfzOU=";
  };
}
