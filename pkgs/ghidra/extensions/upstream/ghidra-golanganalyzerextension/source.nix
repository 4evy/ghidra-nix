{ fetchFromGitHub }:
let
  version = "1.4.0";
in
{
  inherit version;
  src = fetchFromGitHub {
    owner = "mooncat-greenpy";
    repo = "Ghidra_GolangAnalyzerExtension";
    rev = version;
    hash = "sha256-bd0NmIql4OHxaWtSvNvbJZLiJUjaRKgkA+nCSiVo478=";
  };
}
