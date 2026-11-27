{ fetchFromGitHub }:
let
  version = "261023";
in
{
  inherit version;
  src = fetchFromGitHub {
    owner = "CERTCC";
    repo = "kaiju";
    rev = version;
    hash = "sha256-kxMZxRwvEoR+VocERv2Fl9DzeJVmQi9CX+tFP5HNaWc=";
  };
}
