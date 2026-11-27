{ fetchFromGitHub }:
let
  version = "2026.08.31";
in
{
  inherit version;
  src = fetchFromGitHub {
    owner = "al3xtjames";
    repo = "ghidra-firmware-utils";
    rev = version;
    hash = "sha256-M2GC2LHitZ9kJ5lOMb8koi4sxXGwXn119KXNb9BYArA=";
  };
}
