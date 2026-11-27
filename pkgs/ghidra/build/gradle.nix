{
  lib,
  stdenv,
  callPackage,
  jdk25,
  gradleJdk,
  pkg,
  dependencyLock,
}:
{
  mitmCache =
    (gradleJdk.fetchDeps {
      inherit pkg;
      data = dependencyLock;
    }).overrideAttrs
      (old: {
        passthru = (old.passthru or { }) // {
          updateScript = callPackage ../deps/update.nix {
            inherit pkg;
            gradle = gradleJdk;
          };
        };
      });
  gradleFlags = [
    "--init-script"
    "${../gradle/tests.gradle}"
  ]
  ++ lib.lists.optionals stdenv.hostPlatform.isDarwin [
    "--max-workers=1"
    "--init-script"
    "${../gradle/darwin/javac.gradle}"
    "-PNIX_JAVAC=${jdk25}/bin/javac"
    "-PNIX_GENERATE_GRAMMAR_WITHOUT_WORKER=true"
  ];
  # Stage the tree directly, without compressing then extracting a ZIP
  # Extension ZIPs are separate tasks
  gradleBuildTask = "assembleAll zipExtensions";
}
