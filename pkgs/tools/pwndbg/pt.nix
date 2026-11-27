{
  gdb-pt-dump,
  updateScript,
}:
gdb-pt-dump.overrideAttrs (old: {
  pname = "pt";
  # Nixpkgs already carries the exact revision required by Pwndbg
  passthru = (old.passthru or { }) // {
    sourceArchive = old.src;
    sourceRevision = old.src.rev;
    inherit updateScript;
  };
})
