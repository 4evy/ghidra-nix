{
  lib,
  buildPythonPackage,
  fetchPypi,
  setuptools,
  wheel,
  build,
  cmake,
  updateScript,
}:
buildPythonPackage (finalAttrs: {
  pname = "capstone6pwndbg";
  version = "8.0.0";
  pyproject = true;
  src = fetchPypi {
    pname = "capstone6pwndbg";
    inherit (finalAttrs) version;
    hash = "sha256-i6EkgLoJVivRzsXnFNhRzlSQwlWZOd93F2Ismm9HVt4=";
  };
  build-system = [
    setuptools
    wheel
    build
  ];
  nativeBuildInputs = [ cmake ];
  # setup.py builds the bundled native library beside the Python bindings
  dontUseCmakeConfigure = true;
  preBuild = ''
    export THREADS="$NIX_BUILD_CORES"
  '';
  doCheck = false;
  doInstallCheck = false;
  passthru = {
    sourceArchive = finalAttrs.src;
    inherit updateScript;
  };
  meta = {
    description = "Pwndbg's namespaced Capstone 6 disassembly bindings";
    homepage = "https://pypi.org/project/capstone6pwndbg/";
    license = lib.licenses.bsd3;
  };
})
