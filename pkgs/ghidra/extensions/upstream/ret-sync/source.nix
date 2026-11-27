{ fetchFromGitHub }:
{
  version = "0-unstable-2026-02-15";
  src = fetchFromGitHub {
    owner = "bootleg";
    repo = "ret-sync";
    rev = "60e7b0fd1bea7bad44da7688801b2bd12fb02040";
    hash = "sha256-pHj9B3X/2ZnQIalZ5yf+MoDZ0jph9/XUStuE28tvjOY=";
  };
}
