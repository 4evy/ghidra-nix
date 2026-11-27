{
  lib,
  buildPythonPackage,
  fetchPypi,
  setuptools,
  updateScript,
}:
buildPythonPackage (finalAttrs: {
  pname = "niche-elf";
  version = "0.3.7";
  pyproject = true;
  src = fetchPypi {
    pname = "niche_elf";
    inherit (finalAttrs) version;
    hash = "sha256-/MsdU6wx/alWnwh0/Du5nr2MzQXxFzrp2GFrxLhkqF8=";
  };
  build-system = [ setuptools ];
  doCheck = false;
  doInstallCheck = false;
  passthru = {
    sourceArchive = finalAttrs.src;
    inherit updateScript;
  };
  meta = {
    description = "ELF generation helpers used by Pwndbg's symbol integration";
    homepage = "https://pypi.org/project/niche-elf/";
    license = lib.licenses.gpl3Only;
  };
})
