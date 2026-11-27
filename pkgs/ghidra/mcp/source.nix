{ fetchFromGitHub, nix-update-script }:
let
  version = "7.1.0";
in
{
  inherit version;
  updateScript = nix-update-script {
    attrPath = "ghidra-mcp-extension";
    extraArgs = [
      "--flake"
      "--override-filename"
      "pkgs/ghidra/mcp/source.nix"
    ];
  };
  src = fetchFromGitHub {
    owner = "bethington";
    repo = "ghidra-mcp";
    tag = "v${version}";
    hash = "sha256-4xWLBpdkktFCf2yI4bHDqpE+jXqZ8k8QdPM9Nh0Yf1w=";
  };
}
