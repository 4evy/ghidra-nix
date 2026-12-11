{
  lib,
  clangStdenv,
  buildPackages,
  stageSourceTrees,
  fetchzip,
  fetchFromGitHub,
  callPackage,
  cmake,
  ninja,
  pkg-config,
  protobuf_21,
  fmt,
  zlib,
  libpng,
  expat,
  pcre2,
  openssl,
}:
let
  updateScript = callPackage ./update { };
  sources = lib.attrsets.mapAttrs (
    _: spec:
    (fetchzip spec).overrideAttrs (old: {
      passthru = (old.passthru or { }) // {
        inherit updateScript;
      };
    })
  ) (builtins.fromJSON (builtins.readFile ./sources.json));
in
clangStdenv.mkDerivation (finalAttrs: {
  pname = "aapt2";
  version = "37.0.0";
  src =
    (fetchFromGitHub {
      owner = "lzhiyong";
      repo = "android-sdk-tools";
      rev = finalAttrs.passthru.sourceRevision;
      hash = "sha256-BkdADhXax9UGfU3jFN0/brL39Hi3QUHK214/6OD96no=";
    }).overrideAttrs
      (old: {
        passthru = (old.passthru or { }) // {
          inherit updateScript;
        };
      });
  # Supply direct standard-library includes and the missing iterator decrement
  patches = [ ./headers.patch ];
  nativeBuildInputs = [
    cmake
    ninja
    pkg-config
    buildPackages.protobuf_21
  ];
  buildInputs = [
    protobuf_21
    fmt
    zlib
    libpng
    expat
    pcre2
    openssl
  ];
  postUnpack = ''
    (
      cd -- "$sourceRoot"
      ${stageSourceTrees (
        lib.attrsets.mapAttrsToList (name: source: {
          inherit source;
          destination = "src/${name}";
        }) sources
      )}
    )
  '';
  postPatch = ''
    cp ${./CMakeLists.txt} CMakeLists.txt
    substituteInPlace src/soong/cc/libbuildversion/libbuildversion.cpp \
      --replace-fail 'char soong_build_number[128] = PLACEHOLDER;' \
        'char soong_build_number[128] = "platform-tools-${finalAttrs.version}";'
    substituteInPlace src/base/tools/aapt2/*.proto \
      --replace-quiet 'frameworks/base/tools/aapt2/' ""
  '';
  cmakeFlags = [
    "-DCMAKE_POLICY_VERSION_MINIMUM=3.5"
    "-DPROTOC_PATH=${lib.meta.getExe buildPackages.protobuf_21}"
  ];
  ninjaFlags = [ "aapt2" ];
  installPhase = ''
    runHook preInstall
    install -Dm755 aapt2 "$out/bin/aapt2"
    runHook postInstall
  '';
  passthru = {
    inherit sources updateScript;
    # Use the source from the release's linked build, not the unrelated tag tree
    sourceRevision = "6f4be162f0927e1c454eb5b67979c361d9cc8edd";
    sourceManifest = ./sources.json;
    cmakeProject = ./CMakeLists.txt;
  };
  meta = {
    description = "Android resource compiler built from AOSP source";
    homepage = "https://android.googlesource.com/platform/frameworks/base";
    license = lib.licenses.asl20;
    sourceProvenance = [ lib.sourceTypes.fromSource ];
    mainProgram = "aapt2";
    platforms = lib.systems.doubles.unix;
  };
})
