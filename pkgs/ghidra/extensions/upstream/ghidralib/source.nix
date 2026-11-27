{ fetchFromGitHub }:
{
  version = "0.2.0-unstable-2026-02-06";
  src = fetchFromGitHub {
    owner = "msm-code";
    repo = "ghidralib";
    rev = "6e4714e36c19937f27af926c66362894797c0049";
    hash = "sha256-0ywxdmLb3NAvcvpqPApC2yjAkqKDnDWptovfAE0aODw=";
  };
}
