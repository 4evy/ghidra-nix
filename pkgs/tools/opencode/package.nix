{
  lib,
  opencode,
  zstd,
}:
let
  version = "2.4.6";
in
if lib.versionOlder opencode.version version then
  opencode.overrideAttrs (
    final: previous: {
      inherit version;
      src = previous.src.override {
        tag = "v${final.version}";
        hash = "sha256-u/JtO1RytUbGYOaUImBDfVro8cAyxd5Crcr5tAmgxk0=";
      };
      # Use the same portable Bun cache as newer Nixpkgs, not per-host installs
      node_modules = null;
      bunDeps = previous.node_modules.overrideAttrs (cache: {
        pname = "opencode-bun-deps";
        nativeBuildInputs = cache.nativeBuildInputs ++ [ zstd ];
        buildPhase = ''
          runHook preBuild
          export BUN_INSTALL_CACHE_DIR="$(mktemp -d)/bun-cache"
          bun pm fetch --os='*' --cpu='*' --libc='*'
          find "$BUN_INSTALL_CACHE_DIR" -mindepth 2 -maxdepth 3 -type l -delete
          find "$BUN_INSTALL_CACHE_DIR" -mindepth 1 -maxdepth 2 -type d -empty -delete

          mkdir -p "$out"
          LC_ALL=C tar \
            --sort=name \
            --mtime="@$SOURCE_DATE_EPOCH" \
            --owner=0 --group=0 --numeric-owner \
            --pax-option=exthdr.name=%d/PaxHeaders/%f,delete=atime,delete=ctime \
            --zstd -cf "$out/bun-cache.tar.zst" \
            -C "$BUN_INSTALL_CACHE_DIR" .
          rm -rf -- "$BUN_INSTALL_CACHE_DIR"
          runHook postBuild
        '';
        dontInstall = true;
        outputHash = "sha256-6eGoLxuDWXzMIkQnjrVOuhZpIYGApTuR6gcFs9UKXf0=";
      });
      nativeBuildInputs = previous.nativeBuildInputs ++ [ zstd ];
      configurePhase = ''
        runHook preConfigure
        export BUN_INSTALL_CACHE_DIR="$(mktemp -d)"
        tar --zstd --no-same-owner \
          -xf "$bunDeps/bun-cache.tar.zst" \
          -C "$BUN_INSTALL_CACHE_DIR"
        bun install \
          --filter './' \
          --filter './packages/app' \
          --filter './packages/cli' \
          --filter './packages/desktop' \
          --offline \
          --frozen-lockfile \
          --ignore-scripts
        patchShebangs node_modules
        patchShebangs packages/*/node_modules
        runHook postConfigure
      '';
      buildPhase =
        builtins.replaceStrings [ "--single --skip-install" ] [ "--single --skip-install --skip-ripgrep" ]
          previous.buildPhase;
      # The inherited updater knows only the old node_modules derivation
      passthru = removeAttrs previous.passthru [ "updateScript" ];
    }
  )
else
  opencode
