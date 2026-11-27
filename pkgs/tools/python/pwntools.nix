{
  lib,
  python3,
  fetchFromGitHub,
  fetchPypi,
  unicorn,
  nix-update-script,
  withDarwinSigning,
}:
let
  unicornLibrary = import ./unicorn.nix {
    inherit unicorn fetchFromGitHub nix-update-script;
  };
  python = python3.override (old: {
    self = python;
    packageOverrides = lib.fixedPoints.composeExtensions (old.packageOverrides or (_: _: { })) (
      final: prev: {
        pyelftools = import ./pyelftools.nix {
          inherit fetchFromGitHub nix-update-script;
          inherit (prev) pyelftools;
        };
        unicorn =
          ((withDarwinSigning prev.unicorn).override { unicorn = unicornLibrary; }).overrideAttrs
            (old: {
              doCheck = false;
              pythonImportsCheck = [ ];
              passthru = (old.passthru or { }) // {
                inherit unicornLibrary;
                inherit (unicornLibrary) updateScript;
                sourceArchive = unicornLibrary.src;
              };
            });
        pwntools = import ./pwntools-package.nix {
          inherit fetchPypi nix-update-script;
          inherit (prev) pwntools;
          inherit (final) pyelftools unicorn;
        };
      }
    );
    # Extend the interpreter through its supported hook, not an attrs overlay
    # This keeps override and withPackages bound to the customized package set
    passthruFun =
      args:
      (old.passthruFun args)
      // {
        inherit unicornLibrary;
        inherit (args.self.pkgs) pwntools pyelftools unicorn;
        # The environment's maintained source is pwntools, not upstream CPython
        inherit (args.self.pkgs.pwntools) updateScript;
      };
  });
in
python
