{
  imports = [
    ./common.nix
    ./services/nixos.nix
    (import ./packages.nix {
      packageOption = [
        "environment"
        "systemPackages"
      ];
      includeClient = false;
    })
  ];
}
