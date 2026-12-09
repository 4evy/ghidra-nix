# ghidra-nix

Ghidra, extensions, and Python support, packaged with Nix from upstream releases
where compatible binaries are available.

## Try it

From this checkout, with Nix flakes enabled:

```sh
nix run .                 # Ghidra
nix run .#ghidra-minimal  # Skip generated platform and API type archives
nix run .#ghidra-full     # With extensions
nix run .#ghidra-pyghidra # With Python 3
```

## Install

Add this flake as an input named `ghidra-nix`, then import the module for your
configuration:

```nix
# Home Manager
imports = [ inputs.ghidra-nix.homeManagerModules.default ];

# Or NixOS
imports = [ inputs.ghidra-nix.nixosModules.default ];

# Or nix-darwin
imports = [ inputs.ghidra-nix.darwinModules.default ];
```

Enable it:

```nix
programs.ghidra.enable = true;
```

This includes extensions, PyGhidra, the Ghidra and ReVa MCP servers, and
AI-client launchers. [REA](https://github.com/morluto/rea), its NativeAOT
server, and JADX are opt-in.
REA uses official Frida release binaries; it does not compile Frida or V8.

The official release supplies Ghidra's Java code and, on x86-64 Linux, the
decompiler and Sleigh compiler. On ARM, Nix compiles the missing native tools.
Nix also builds the local compatibility patches, generated type archives, and
extensions without a matching upstream release.

After applying your configuration, run `ghidra`, `ghidra-python`, or an AI
client from your target directory:

```sh
ghidra-codex
# Also: ghidra-claude, ghidra-opencode, ghidra-pi, ghidra-omp
```

Bring your own client credentials. Launchers use the client on `PATH` unless
you set its `package` option. MCP backends start on demand, with no persistent
service or public listener enabled by default. Backends have separate
analysis state, not one shared GUI session.

`ghidra-omp` also selects Ghidra for OMP's native `read` binary views and
`dsm` database API. It uses the profile's Ghidra installation, extensions,
JDK, and Python instead of downloading another runtime. Native OMP databases
and MCP projects remain separate. Close any already-open OMP Ghidra database
before switching runtimes; OMP otherwise reuses its live worker.

## Customize

```nix
programs.ghidra = {
  enable = true;
  headless.maxMemory = "8G";
  ai.clients.claude.enable = false;
  ai.servers.rea.enable = true;
  ai.servers.jadx.enable = true;
};
```

- [Ghidra options](modules/ghidra.nix)
- [AI clients and MCP servers](modules/ai)
- [Standalone packages](default.nix)

The base package also includes platform and API type archives. Run
`PopulatePlatformKnowledge.java` from Ghidra's Script Manager under **Data
Types** to populate an imported program.
[Implementation and profiles](pkgs/ghidra/knowledge/PopulatePlatformKnowledge.java)

## Development

```sh
nix develop
nix fmt             # Format source files
nix fmt -- --ci     # Check formatting
```

Refresh flake inputs without building packages:

```sh
nix flake update
```

Package-specific `passthru.updateScript` commands may build dependency caches.
Keep native bindings matched to their consumers' lockfiles, as handled by the
[npm source updater](pkgs/tools/update/npm.nix).
