{ fetchFromGitHub }:
let
  version = "3.2.0";
in
{
  inherit version;
  src = fetchFromGitHub {
    owner = "antoniovazquezblanco";
    repo = "GhidraFindcrypt";
    rev = "v${version}";
    hash = "sha256-6QtvzJF1SoDnwf3Nzg3xDMSHbOTCC48TfxkNm9TOEAs=";
  };
}
