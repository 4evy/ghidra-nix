{ lib, ... }:
let
  source = lib.cleanSourceWith {
    src = ../.;
    filter =
      path: type:
      lib.cleanSourceFilter path type
      && !lib.elem (baseNameOf path) [
        ".direnv"
        ".rumdl_cache"
        ".ruff_cache"
        ".sc"
        ".venv"
        "__pycache__"
      ];
  };
in
{
  perSystem =
    { config, pkgs, ... }:
    {
      formatter = pkgs.treefmt.withConfig ./treefmt.nix;

      devShells.default = pkgs.mkShellNoCC {
        packages = [
          config.formatter
          pkgs.deadnix
          pkgs.gitMinimal
          pkgs.jq
          pkgs.nix
          pkgs.nix-update
          pkgs.nixfmt
          (pkgs.python315.withPackages (ps: [
            ps.json5
            ps.requests
            ps.semantic-version
            ps.tomlkit
          ]))
        ];
      };

      checks = {
        formatting = config.formatter.check source;
        deadnix = pkgs.runCommand "ghidra-nix-deadnix" { } ''
          ${lib.meta.getExe pkgs.deadnix} --fail ${source}
          touch "$out"
        '';
      };
    };
}
