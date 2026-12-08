{
  version = "17.31.1";
  # Match the npm publication and Frida release's frida-node submodule
  lockRevision = "082b834430fb7eeefaa2f5d7a63d1306ce8249e1";
  lockHash = "sha256-jVuzLjGOmlf0xD1uAD3ZS7j2YROxiWVx/2QPt5DYUIY=";
  npmHash = "sha256-8pmtlQQQ2hsq/trY2QiUf99Ji9/JtjsWGM+lAI/o8AU=";
  npmDepsHash = "sha256-RH98imT4Kfhc2pNUNlDbzPeJ65u/OF07jO5PRcEfvZ8=";
  platforms = {
    aarch64-darwin = {
      node.target = "darwin-arm64";
      node.hash = "sha256-Y4Ik+OWHSg3sog9CE4O8SXIiUjHJXibaNDxsOPWaZOc=";
      core.target = "macos-arm64";
      core.hash = "sha256-YmzQpyV+jvD57FCuxPGBjitVPgTZ5n4UTC3Iy1fUYDA=";
    };
    aarch64-linux = {
      node.target = "linux-arm64";
      node.hash = "sha256-wi5luM79dVz3xvYNGN5y/4AGWcETXWx8pCiUXLATeQw=";
      core.target = "linux-arm64";
      core.hash = "sha256-E3tAxfNYUcbRfPTeqyO3uP11id/5oqYwlC72XJpa+J8=";
    };
    x86_64-linux = {
      node.target = "linux-x64";
      node.hash = "sha256-MN8Npde7MPnSUvPc9an9jvCbajiXJTA2jWbI+lnvTw8=";
      core.target = "linux-x86_64";
      core.hash = "sha256-T8JRAYTfZybAcgNbZOD2+SShhh/u6tbIZhAHp94xg+0=";
    };
  };
}
