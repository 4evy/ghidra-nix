{
  python315,
  nix-update-script,
  attrPath,
  npmName,
  repository,
  npmBinding ? null,
  filename,
  lockedDependencies ? { },
  sourceKind ? "npm",
}:
let
  python = python315.withPackages (ps: [
    ps.requests
    ps.semantic-version
  ]);
  command = nix-update-script {
    inherit attrPath;
    extraArgs = [
      "--flake"
      "--version=skip"
    ];
  };
in
[
  python.interpreter
  ./source.py
  (builtins.toJSON {
    inherit
      attrPath
      npmName
      repository
      npmBinding
      filename
      lockedDependencies
      sourceKind
      command
      ;
  })
]
