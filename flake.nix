{
  outputs =
    inputs:
    let
      packageModule = {
        imports = [
          inputs.flake-parts.flakeModules.easyOverlay
          ./flake/packages.nix
        ];
      };
      module =
        path:
        { lib, pkgs, ... }:
        {
          imports = [ path ];
          _module.args.ghidraPkgs = lib.mkDefault (
            import inputs.nixpkgs {
              inherit (pkgs.stdenv.hostPlatform) system;
              config = { };
            }
          );
        };
    in
    inputs.flake-parts.lib.mkFlake { inherit inputs; } {
      imports = [
        inputs.flake-parts.flakeModules.flakeModules
        packageModule
        ./flake/development.nix
      ];

      systems = [
        "x86_64-linux"
        "aarch64-linux"
        "aarch64-darwin"
      ];

      flake = {
        flakeModules.default = packageModule;
        nixosModules.default = module ./modules/nixos.nix;
        homeManagerModules.default = module ./modules/home-manager.nix;
        darwinModules.default = module ./modules/darwin.nix;
      };
    };

  description = "Ghidra release binaries and independently usable components packaged with Nix";

  inputs = {
    nixpkgs.url = "https://channels.nixos.org/nixos-unstable/nixexprs.tar.zst";
    flake-parts = {
      url = "github:hercules-ci/flake-parts";
      inputs.nixpkgs-lib.follows = "nixpkgs";
    };
  };
}
