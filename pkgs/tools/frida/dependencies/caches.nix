{
  buildGoModule,
  fetchNpmDeps,
  src,
  version,
  updateScript,
}:
let
  npmCache =
    name: directory: hash:
    (fetchNpmDeps {
      name = "frida-${name}-npm-deps";
      src = "${src}/subprojects/frida-core/${directory}";
      inherit hash;
    }).overrideAttrs
      (old: {
        passthru = (old.passthru or { }) // {
          inherit updateScript;
        };
      });
in
{
  goModules =
    (buildGoModule {
      pname = "frida-compiler";
      inherit src version;
      modRoot = "subprojects/frida-core/src/compiler";
      proxyVendor = true;
      vendorHash = "sha256-QykyX9P+cay5gn7hMMIw6ORVx00Jt1/uPp0jnWXGnZA=";
      passthru.updateScript = updateScript;
    }).goModules.overrideAttrs
      (old: {
        passthru = (old.passthru or { }) // {
          inherit updateScript;
        };
      });

  npm = {
    compiler = npmCache "compiler" "src/compiler" "sha256-/cUPX8XRACJv853Lpp+SOP7QuBQHAgi5TuIsmmsk70A=";
    barebone = npmCache "barebone" "src/barebone" "sha256-eYreHu47rIFvHehcDuwgktVag1ziFJRvdSkeHq1hkuk=";
    osanalytics =
      npmCache "osanalytics" "src/darwin/agent/osanalytics"
        "sha256-7sQ1Xi9sWOFGoajoWzx3FzGEqIFOGHxhACXxZoMu2NU=";
    reportcrash =
      npmCache "reportcrash" "src/darwin/agent/reportcrash"
        "sha256-b0QL2QfZ1jy47/zDB3D1czHJz+6UuiYOerpw3brjeUI=";
  };
}
