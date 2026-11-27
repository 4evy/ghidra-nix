{ fetchFromGitHub }:
let
  version = "7.3.2";
in
{
  inherit version;
  src = fetchFromGitHub {
    owner = "cyberkaida";
    repo = "reverse-engineering-assistant";
    rev = "v${version}";
    hash = "sha256-rCLaC2VZyKpgFsAgY9gxWmHCMccyRsoRncynur4zvhs=";
  };
}
