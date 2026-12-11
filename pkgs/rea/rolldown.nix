{
  callPackage,
  fetchurl,
  rolldownBinding,
}:

rolldownBinding.overrideAttrs (
  final: previous: {
    # REA's runtime bundler needs the binding paired with its locked Rolldown JS
    version = "1.3.4";
    src = fetchurl {
      name = "rolldown-${final.version}.tar.gz";
      url = "https://codeload.github.com/rolldown/rolldown/tar.gz/refs/tags/v${final.version}";
      hash = "sha256-wfmCTKNh12PqrX+sxTZtF8cMX2+z10pv79NmAZEhg2s=";
    };
    cargoHash = "sha256-yZNOvzwoh9hzzvItY5tZlhIRgQrFYMrHdt/brNeS+cU=";
    passthru = previous.passthru // {
      npmHashes = {
        linux-x64-gnu = "sha512-W9mGtTa0w4fWh8RLMNPyaEhhcuqUfO07Q4I1bBc4PDMNg7gQSw0yPQNQ3D0qwbkXwxbyL4YrIzc8n6k1vuFExQ==";
        linux-arm64-gnu = "sha512-nwHqdlRZS6GWBef3dG5/pMY6RNTBBUjj7s0Da+m6xsFpe7jx6IC46SLZcCu8f46JOfCovZmwnrz51EzGE+7Fyw==";
        darwin-arm64 = "sha512-RCgxTI4AJQxhVF//BI3ImQOsXTHrF4Eg+f99jBy8WoETA2kSEGFxpnrVmW0leQq/2aBR4R5AC6csmy3rc66e3Q==";
        darwin-x64 = "sha512-zNPJVVPUaDEj+L0lImoK3rFv2b+Z5gNijI6DWu/fcD3/1TfmRXKb9ZyxbSN+2AhlctqjbNzUvCsMa+EBhnEM4Q==";
      };
      updateScript = callPackage ../tools/rolldown/update.nix { } {
        attrPath = "rea.rolldownBinding";
        filename = "pkgs/rea/rolldown.nix";
      };
    };
  }
)
