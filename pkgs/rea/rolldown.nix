{ fetchurl, rolldownBinding }:

rolldownBinding.overrideAttrs (
  final: previous: {
    # REA's runtime bundler needs the binding paired with its locked Rolldown JS
    version = "1.3.3";
    src = fetchurl {
      name = "rolldown-${final.version}.tar.gz";
      url = "https://codeload.github.com/rolldown/rolldown/tar.gz/refs/tags/v${final.version}";
      hash = "sha256-PB+VmP/q9rNYV6Wvha/Z1XMaO9BWnGY/Fy1Z6tfn9F8=";
    };
    cargoHash = "sha256-j2bPM3VvS8kJmaBrfm9dJKIpyJcYyIo23EeN/9IieEE=";
    passthru = removeAttrs previous.passthru [ "updateScript" ];
  }
)
