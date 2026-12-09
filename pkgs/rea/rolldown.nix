{
  callPackage,
  fetchurl,
  rolldownBinding,
}:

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
    passthru = previous.passthru // {
      npmHashes = {
        linux-x64-gnu = "sha512-nmW1O4BbNEmQI9+KTHbJgbDv0EuyZy64oBnRlMCtLJ8lQMIJ/H/iziQ0g2IUlHEhNrSebGvs9cRrlRj8oEfP+g==";
        linux-arm64-gnu = "sha512-XAyLqWSoEKVc8wsDbCIz5o2sBY6ye+0YByK9ib5QxFReoM1KHyThSHsdUODa1DKNzlEfae+p9QwK62LsVwo6Nw==";
        darwin-arm64 = "sha512-6pMLYsUiQJXPkUj/CG447hOBKtbe+hjWw/wbxe/mucoPKgnLSVRTzey7s0kXfqrjxhDd3gQ2hj6lgUKRumsIzw==";
        darwin-x64 = "sha512-Lz+TskwvhceQgwnP+0ox5ZeL7HDDXHKWVRpOqC1Eo05y6rYyfvvep0msGqC95kQTykXrmGgP6qwJB1NdgNZVhg==";
      };
      updateScript = callPackage ../tools/rolldown/update.nix { } {
        attrPath = "rea.rolldownBinding";
        filename = "pkgs/rea/rolldown.nix";
      };
    };
  }
)
