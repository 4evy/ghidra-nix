{
  version = "17.28.0";
  # Match the npm publication and Frida release's frida-node submodule
  lockRevision = "633b20e7760286fc2c72a2a3d89fc936584fe2a9";
  lockHash = "sha256-jVuzLjGOmlf0xD1uAD3ZS7j2YROxiWVx/2QPt5DYUIY=";
  npmHash = "sha256-Xq6NkK2a2NPYI4KhlyOTZKwSmZZL25k/Tn+m5Z1IN0M=";
  npmDepsHash = "sha256-RH98imT4Kfhc2pNUNlDbzPeJ65u/OF07jO5PRcEfvZ8=";
  platforms = {
    aarch64-darwin = {
      node.target = "darwin-arm64";
      node.hash = "sha256-D2PScg+1ev3TP9RgDGuwepMYRN1J5vziPEgh3E4BIBQ=";
      core.target = "macos-arm64";
      core.hash = "sha256-yDwETnk6SRj0O3nbPCucp9nwvbEGQLXwgNn37a0+WcU=";
    };
    aarch64-linux = {
      node.target = "linux-arm64";
      node.hash = "sha256-ggKzSZaDWtuIriuod/nDG1JYHKMCY9fC8pYB0oH0rP0=";
      core.target = "linux-arm64";
      core.hash = "sha256-wKwkiqwrwbkUkilnpYTPUliF9auMnwNPgpJY7s8B+oY=";
    };
    x86_64-linux = {
      node.target = "linux-x64";
      node.hash = "sha256-bKPayye0k6wwXL1t6cmYf/rduUqutZvTu336LfTupus=";
      core.target = "linux-x86_64";
      core.hash = "sha256-Enn5FDbmbyPupk3nKBXi/Wipemg0o9+ZSCLsmKkClJ8=";
    };
  };
}
