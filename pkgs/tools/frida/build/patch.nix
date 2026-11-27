{
  lib,
  stdenv,
  darwin,
  rcodesign,
  replaceVars,
  deps,
  buildPython,
  librarySources,
}:
{
  patches = [
    ../patches/compat-booleans.patch
  ]
  ++ lib.lists.optionals stdenv.hostPlatform.isLinux [
    ../patches/linux/unwind-pointer.patch
  ]
  ++ lib.lists.optionals stdenv.hostPlatform.isDarwin [
    (replaceVars ../patches/darwin/environment.patch {
      inherit rcodesign;
      darwinMinVersion = stdenv.hostPlatform.darwinMinVersion;
      rawClang = stdenv.cc.cc;
      darwinBinutils = darwin.binutils-unwrapped;
      libresolvDev = lib.attrsets.getDev deps.libresolvArm64e;
      libresolvLib = lib.attrsets.getLib deps.libresolvArm64e;
      libcxxDev = lib.attrsets.getDev deps.libcxxArm64e;
      libcxxLib = lib.attrsets.getLib deps.libcxxArm64e;
    })
    ../patches/darwin/artifact-signing.patch
    ../patches/darwin/static-tls.patch
  ];

  postPatch = ''
    # Parent and compatibility builds must use the same patched Meson
    substituteInPlace releng/env.py \
      --replace-fail \
      'INTERNAL_MESON_ENTRYPOINT = Path(__file__).resolve().parent / "meson" / "meson.py"' \
      'INTERNAL_MESON_ENTRYPOINT = Path("${lib.meta.getExe deps.meson}")'

    # Meson makes these templates executable after patchShebangs has run
    for script in \
      gobject/glib-genmarshal \
      gobject/glib-mkenums \
      gio/gdbus-2.0/codegen/gdbus-codegen; do
      substituteInPlace subprojects/glib/$script.in \
        --replace-fail '#!@PYTHON@' '#!${lib.meta.getExe' buildPython "python3"}'
    done
    patchShebangs releng/*.py subprojects/frida-{core,gum}/tools
    patchShebangs ${
      lib.strings.escapeShellArgs (map (name: "subprojects/${name}") (builtins.attrNames librarySources))
    }
  '';
}
