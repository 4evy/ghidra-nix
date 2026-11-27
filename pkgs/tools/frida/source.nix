{ fetchFromGitHub, callPackage }:
let
  version = "17.28.0";
in
(fetchFromGitHub {
  owner = "frida";
  repo = "frida";
  tag = version;
  fetchSubmodules = true;
  hash = "sha256-bguOkqsWgfvT059uJHjcoPvU9aQeDdsv4O/l7eX4yyc=";
}).overrideAttrs
  (old: {
    inherit version;
    passthru = (old.passthru or { }) // {
      updateScript = callPackage ./update/default.nix { };
    };
  })
