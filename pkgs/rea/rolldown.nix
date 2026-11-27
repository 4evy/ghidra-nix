{ fetchurl, rolldownBinding }:

rolldownBinding.overrideAttrs (
  final: previous: {
    # REA's runtime bundler needs the binding paired with its locked Rolldown JS
    version = "1.2.12";
    src = fetchurl {
      name = "rolldown-${final.version}.tar.gz";
      url = "https://codeload.github.com/rolldown/rolldown/tar.gz/refs/tags/v${final.version}";
      hash = "sha256-DwZsCPodL8K6GlwCyWJPj42N+Kv4Qjs9sDb4FTn3n24=";
    };
    cargoHash = "sha256-eEm+4Q4hmSV3QN0kDYD4Zpph2x65l1hnXhuqff0zEeM=";
    passthru = removeAttrs previous.passthru [ "updateScript" ];
  }
)
