{ fetchFromGitHub }:
{
  version = "0-unstable-2026-12-10";
  src = fetchFromGitHub {
    owner = "bootleg";
    repo = "ret-sync";
    rev = "8b3559b2447e6e1c7dba850019687b2d21a6e601";
    hash = "sha256-pQbJqFGWyIa6cz0yyrVUhrYWTMhvzQM5p1lekqnDy+4=";
  };
}
