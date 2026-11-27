{ lib }:
let
  inherit (lib) types;
  inherit (lib.options) mkOption;
  optional =
    type: description:
    mkOption {
      type = types.nullOr type;
      default = null;
      inherit description;
    };
  text = optional types.nonEmptyStr;
  absolute = description: optional (types.strMatching "/.*") description;
  integer = minimum: maximum: optional (types.ints.between minimum maximum);
  timeout = integer 1 2147483647;
  positive = integer 1 9007199254740991;
  strings = optional (types.listOf types.str);
in
{
  REA_ANALYSIS_PROVIDER = optional (types.strMatching "[a-z][a-z0-9-]*") ''
    Analysis provider ID or auto. Requests can override it.
  '';
  REA_LOG_LEVEL = optional (types.enum [
    "trace"
    "debug"
    "info"
    "warn"
    "error"
    "fatal"
    "silent"
  ]) "REA log level.";
  GHIDRA_INSTALL_DIR = absolute "Ghidra installation directory. Null keeps the compatible packaged client.";
  JAVA_HOME = absolute "Java home used by Ghidra and JADX. Null keeps the packaged JDK.";
  REA_GHIDRA_STARTUP_TIMEOUT_MS = timeout "Ghidra startup timeout in milliseconds.";
  REA_GHIDRA_DECOMPILE_TIMEOUT_SECONDS =
    integer 1 2147483
      "Ghidra decompilation timeout in seconds. Null leaves it unbounded.";
  REA_GHIDRA_LANGUAGE_ID = text "Ghidra processor/language ID override.";
  REA_GHIDRA_COMPILER_SPEC_ID = text "Compiler spec ID. Needs a runtime language ID.";
  REA_GHIDRA_DISABLED_ANALYZERS = strings "Ghidra analyzers to disable.";
  REA_GHIDRA_SEED_FILE = absolute "Existing function seed file.";
  REA_GHIDRA_NATIVEAOT_JAR = absolute "Compatible NativeAOT analyzer JAR.";
  REA_HOPPER_STARTUP_TIMEOUT_MS = timeout "Hopper startup timeout in milliseconds.";
  HOPPER_LAUNCHER_PATH = text "Path to your Hopper launcher.";
  HOPPER_TARGET_PATH = text "Hopper target or database path.";
  HOPPER_TARGET_KIND = optional (types.enum [
    "executable"
    "database"
  ]) "Hopper target kind.";
  HOPPER_LOADER_ARGS_JSON = strings "Hopper loader args.";
  REA_IDA_MCP_CONFIG = absolute ''
    Runtime IDA MCP registration JSON. Keep credentials outside the Nix store.
  '';
  REA_JEB_MCP_URL = text "Running JEB MCP endpoint. This doesn't start JEB.";
  REA_JEB_MCP_TIMEOUT_MS = timeout "JEB catalog and tools/call timeout in milliseconds.";
  REA_ILSPY_CMD_PATH = absolute "Caller-supplied ilspycmd executable.";
  REA_SWIFTC_COMPILE_TIMEOUT_MS = timeout "Darwin process helper compile timeout in milliseconds.";
  REA_MCP_MAX_RESPONSE_BYTES =
    integer 10485760 9007199254740991
      "MCP response limit in bytes. The client needs to accept it too.";
  REA_MCP_INPUT_SCHEMA_PROFILE = optional (types.enum [
    "compact"
    "full"
  ]) "Advertised MCP input schema profile.";
  REA_MCP_OUTPUT_SCHEMA_PROFILE = optional (types.enum [
    "full"
    "off"
  ]) "Advertised MCP output schema profile.";
  REA_MCP_INITIALIZE_BUDGET_MS = timeout "MCP initialization budget in milliseconds.";
  REA_MCP_TOOLS_LIST_BUDGET_MS = timeout "MCP tools/list budget in milliseconds.";
  REA_MCP_FIRST_CATALOG_BUDGET_MS = timeout "MCP first-catalog budget in milliseconds.";
  REA_MCP_DOCTOR_DEADLINE_MS = timeout "MCP doctor deadline in milliseconds.";
  REA_BRIDGE_MAX_REQUEST_BYTES = integer 7464 536870887 ''
    Bridge frame limit in bytes. Start Hopper and Cutter with the same value.
  '';
  REA_ASAR_MAX_HEADER_BYTES = integer 1 268435456 "Max ASAR header/index bytes.";
  REA_CAPTURE_DECODER_OLD_GENERATION_MIB =
    integer 8 16384
      "Capture decoder old-generation heap in MiB.";
  REA_REGEX_MATCHING_DEADLINE_MS = timeout "Regex deadline in milliseconds.";
  REA_REGEX_WORKER_HEAP_REQUEST_MIB = integer 7 16384 "Regex worker old-generation heap in MiB.";
  REA_REFERENCE_SECRET_PATTERNS_JSON = strings ''
    Redaction patterns for reference sources, not credentials. No secrets here.
  '';
  REA_JADX_HEAP_MIB = positive "JADX maximum Java heap in MiB.";
  REA_JADX_ACTIVE_PROCESSOR_COUNT = integer 1 2147483647 "JADX Java active processor count.";
  REA_JADX_OPERATION_TIMEOUT_MS = timeout "JADX operation timeout in milliseconds.";
  REA_KUNA_CACHE_DIR = absolute ''
    Writable Kuna cache directory, not a store path. Also isolates its HOME
    and XDG_CACHE_HOME. Null uses REA's per-user cache.
  '';
  REA_KUNA_CACHE_MAX_BYTES =
    integer 1048576 9007199254740991
      "Kuna project cache size limit in bytes.";
  REA_KUNA_TIMEOUT_MS = timeout "Kuna single-function timeout in milliseconds.";
  REA_KUNA_PROJECT_TIMEOUT_MS = timeout "Kuna project export and query timeout in milliseconds.";
  REA_KUNA_JOBS = integer 1 32 "Kuna parallel decode jobs.";
  REA_CUTTER_BRIDGE_DIR = absolute ''
    Private writable Cutter session directory. Start Cutter with the same path.
  '';
  REA_BROWSER_EXECUTABLE = absolute "Your Chromium executable for browser module resolution.";
  REA_BROWSER_NO_SANDBOX = optional types.bool "Disable Chromium's sandbox.";
  REA_PWNTOOLS_MAX_INPUT_BYTES = integer 1 1073741824 "Max artifact bytes for the pwntools decoder.";
  MCP_HOST = text "Bind host for rea mcp --http. Defaults to loopback.";
  MCP_PORT = integer 0 65535 "Port for rea mcp --http. Zero picks an ephemeral port.";
}
