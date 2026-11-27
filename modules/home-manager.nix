{
  imports = [
    ./common.nix
    ./client.nix
    ./services/home-manager.nix
    (import ./packages.nix {
      packageOption = [
        "home"
        "packages"
      ];
    })
  ];
}
