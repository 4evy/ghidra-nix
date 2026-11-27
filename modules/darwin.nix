{
  imports = [
    ./common.nix
    ./client.nix
    ./services/darwin.nix
    (import ./packages.nix {
      packageOption = [
        "environment"
        "systemPackages"
      ];
    })
  ];
}
