{
  lib,
  stdenv,
  darwin,
  python3,
  nodejs_26,
  ninja,
  prefetch-npm-deps,
  writeShellScriptBin,
  writeText,
  deps,
}:
let
  buildPython = python3.withPackages (packages: [ packages.setuptools ]);
  nativeFile = writeText "frida-build-machine.ini" (
    ''
      [binaries]
      python = '${lib.meta.getExe' buildPython "python3"}'
      python3 = '${lib.meta.getExe' buildPython "python3"}'
    ''
    # Frida's modulator requires GNU-compatible nm options on Mach-O too
    + lib.strings.optionalString stdenv.hostPlatform.isDarwin ''
      nm = '${lib.meta.getExe' darwin.binutils-unwrapped "nm"}'
    ''
  );
  # Compatibility builds invoke Meson separately from the outer Ninja build
  nestedNinja = writeShellScriptBin "frida-ninja" ''
    exec ${lib.meta.getExe ninja} -j"$NIX_BUILD_CORES" "$@"
  '';
  # Upstream's npm builders share this dispatcher, but keep their pinned caches
  # separate and use the source-built esbuild instead of optional npm binaries
  npm = writeShellScriptBin "npm" ''
    set -euo pipefail
    case "$(${lib.meta.getExe nodejs_26} -p 'require("./package.json").name')" in
      frida-compiler-shims) cache=${deps.npm.compiler} ;;
      frida-barebone-script-runtime) cache=${deps.npm.barebone} ;;
      frida-osanalytics-agent) cache=${deps.npm.osanalytics} ;;
      frida-reportcrash-agent) cache=${deps.npm.reportcrash} ;;
      *) echo "Unknown Frida npm project: $PWD" >&2; exit 1 ;;
    esac
    export npmDeps="$cache"
    export CACHE_MAP_PATH="$PWD/.npm-cache-map"
    export NIX_NODEJS_BUILDNPMPACKAGE=1
    if [ ! -e "$CACHE_MAP_PATH" ]; then
      ${lib.meta.getExe' prefetch-npm-deps "prefetch-npm-deps"} --map-cache
      ${lib.meta.getExe' prefetch-npm-deps "prefetch-npm-deps"} --fixup-lockfile "$PWD/package-lock.json"
    fi
    export npm_config_cache="$cache"
    ${lib.meta.getExe' nodejs_26 "npm"} --offline --ignore-scripts --omit=optional "$@"
    if [ -d node_modules/esbuild ]; then
      mkdir -p node_modules/.bin
      ln -sf ${lib.meta.getExe' deps.esbuild "esbuild"} node_modules/.bin/esbuild
    fi
  '';
in
builtins.mapAttrs
  (
    _: package:
    package.overrideAttrs (old: {
      passthru = (old.passthru or { }) // {
        inherit (deps) updateScript;
      };
    })
  )
  {
    inherit
      buildPython
      nativeFile
      nestedNinja
      npm
      ;
  }
